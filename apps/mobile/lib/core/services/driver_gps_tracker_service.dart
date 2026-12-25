import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sop_workflow_models.dart';
import '../network/pool_station_api.dart';

const String _kOfflineQueueKey = 'sop_gps_offline_queue_v1';

class DriverGpsState {
  const DriverGpsState({
    this.isTracking = false,
    this.activeBookingId,
    this.activeBookingCode,
    this.activePlateNumber,
    this.lastLat,
    this.lastLon,
    this.lastPingSuccessAt,
    this.queuedOfflineCount = 0,
    this.warningMessage,
    this.isGpsDisabled = false,
    this.statusLabel = 'Siaga (GPS non-aktif di luar perjalanan)',
  });

  final bool isTracking;
  final String? activeBookingId;
  final String? activeBookingCode;
  final String? activePlateNumber;
  final double? lastLat;
  final double? lastLon;
  final DateTime? lastPingSuccessAt;
  final int queuedOfflineCount;
  final String? warningMessage;
  final bool isGpsDisabled;
  final String statusLabel;

  int get silentMinutes {
    final last = lastPingSuccessAt;
    if (!isTracking || last == null) return 0;
    return DateTime.now().difference(last).inMinutes;
  }

  DriverGpsState copyWith({
    bool? isTracking,
    String? activeBookingId,
    bool clearBooking = false,
    String? activeBookingCode,
    String? activePlateNumber,
    double? lastLat,
    double? lastLon,
    DateTime? lastPingSuccessAt,
    int? queuedOfflineCount,
    String? warningMessage,
    bool clearWarning = false,
    bool? isGpsDisabled,
    String? statusLabel,
  }) {
    return DriverGpsState(
      isTracking: isTracking ?? this.isTracking,
      activeBookingId:
          clearBooking ? null : (activeBookingId ?? this.activeBookingId),
      activeBookingCode:
          clearBooking ? null : (activeBookingCode ?? this.activeBookingCode),
      activePlateNumber:
          clearBooking ? null : (activePlateNumber ?? this.activePlateNumber),
      lastLat: lastLat ?? this.lastLat,
      lastLon: lastLon ?? this.lastLon,
      lastPingSuccessAt: lastPingSuccessAt ?? this.lastPingSuccessAt,
      queuedOfflineCount: queuedOfflineCount ?? this.queuedOfflineCount,
      warningMessage:
          clearWarning ? null : (warningMessage ?? this.warningMessage),
      isGpsDisabled: isGpsDisabled ?? this.isGpsDisabled,
      statusLabel: statusLabel ?? this.statusLabel,
    );
  }
}

class DriverGpsTrackerNotifier extends Notifier<DriverGpsState> {
  StreamSubscription<Position>? _posSub;
  StreamSubscription<ServiceStatus>? _svcSub;
  Timer? _heartbeatTimer;
  bool _sending = false;
  final List<SopTelemetryPoint> _offlineQueue = <SopTelemetryPoint>[];

  @override
  DriverGpsState build() {
    ref.onDispose(_teardownStreams);
    _restoreOfflineQueue();
    return const DriverGpsState();
  }

  void _teardownStreams() {
    _posSub?.cancel();
    _posSub = null;
    _svcSub?.cancel();
    _svcSub = null;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  Future<void> _restoreOfflineQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kOfflineQueueKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) {
        _offlineQueue.clear();
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            _offlineQueue.add(SopTelemetryPoint.fromJson(item));
          }
        }
        state = state.copyWith(queuedOfflineCount: _offlineQueue.length);
      }
    } catch (_) {
      // ignore local storage corruption
    }
  }

  Future<void> _persistOfflineQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_offlineQueue.map((e) => e.toJson()).toList());
      await prefs.setString(_kOfflineQueueKey, encoded);
    } catch (_) {
      // ignore
    }
  }

  Future<bool> ensureLocationReady() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      state = state.copyWith(
        isGpsDisabled: true,
        warningMessage:
            'Layanan GPS perangkat mati! Nyalakan Lokasi segera agar tidak terkena peringatan audit 10 menit.',
      );
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      state = state.copyWith(
        isGpsDisabled: true,
        warningMessage:
            'Izin lokasi ditolak. Aktifkan izin Lokasi untuk Pool Station di Pengaturan HP.',
      );
      return false;
    }

    state = state.copyWith(isGpsDisabled: false, clearWarning: true);
    return true;
  }

  /// Auto-start saat perjalanan berstatus CHECKED_OUT_ON_TRIP & requiresGpsTracking = true
  Future<void> startForTrip({
    required String bookingId,
    required String bookingCode,
    required String plateNumber,
  }) async {
    if (state.isTracking && state.activeBookingId == bookingId) return;

    _teardownStreams();
    state = state.copyWith(
      isTracking: true,
      activeBookingId: bookingId,
      activeBookingCode: bookingCode,
      activePlateNumber: plateNumber,
      lastPingSuccessAt: DateTime.now(),
      statusLabel: 'GPS Aktif · $plateNumber ($bookingCode)',
      clearWarning: true,
    );

    final ready = await ensureLocationReady();
    if (!ready) {
      await _reportDeviceEvent(bookingId, 'GPS_DISABLED');
    } else {
      _attachStreams(bookingId, bookingCode, plateNumber);
      await pingNow();
    }

    // Timer watchdog lokal tiap 25 detik (fallback ping + cek 10 menit hening)
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      _onPeriodicTick();
    });
  }

  void _attachStreams(String bookingId, String bookingCode, String plateNumber) {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      try {
        _svcSub = Geolocator.getServiceStatusStream().listen((svcStatus) {
          if (svcStatus == ServiceStatus.disabled) {
            state = state.copyWith(
              isGpsDisabled: true,
              warningMessage:
                  'PERINGATAN: GPS perangkat dimatikan saat perjalanan aktif! Kejadian ini dicatat ke audit.',
              statusLabel: 'GPS MATI — Aktifkan segera!',
            );
            _reportDeviceEvent(bookingId, 'GPS_DISABLED');
          } else {
            state = state.copyWith(
              isGpsDisabled: false,
              clearWarning: true,
              statusLabel: 'GPS Aktif · $plateNumber ($bookingCode)',
            );
            pingNow();
          }
        });
      } catch (_) {
        // platform does not support service status stream
      }
    }

    late final LocationSettings locSettings;
    if (!kIsWeb && Platform.isAndroid) {
      locSettings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
        intervalDuration: const Duration(seconds: 20),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: 'Pool Station — Perjalanan Aktif',
          notificationText: 'Melacak unit $plateNumber ($bookingCode) · Auto-stop saat masuk pool',
          enableWakeLock: true,
        ),
      );
    } else {
      locSettings = const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
      );
    }

    _posSub = Geolocator.getPositionStream(locationSettings: locSettings).listen(
      (pos) {
        _handlePosition(bookingId, pos);
      },
      onError: (_) {
        state = state.copyWith(
          warningMessage:
              'Sinyal lokasi terganggu. Mencoba membaca ulang koordinat...',
        );
      },
    );
  }

  Future<void> _onPeriodicTick() async {
    final bkgId = state.activeBookingId;
    if (!state.isTracking || bkgId == null) return;

    // Cek peringatan lokal 10 menit tanpa ping berhasil
    if (state.silentMinutes >= 10) {
      state = state.copyWith(
        warningMessage:
            'PERINGATAN: Lokasi kendaraan tidak terdeteksi >= ${state.silentMinutes} menit. Pastikan GPS & internet aktif untuk audit.',
      );
    }

    await pingNow();
  }

  Future<void> pingNow() async {
    final bkgId = state.activeBookingId;
    if (!state.isTracking || bkgId == null || _sending) return;

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      state = state.copyWith(
        isGpsDisabled: true,
        warningMessage:
            'PERINGATAN: GPS perangkat mati saat perjalanan berlangsung!',
      );
      await _reportDeviceEvent(bkgId, 'GPS_DISABLED');
      return;
    }

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      await _handlePosition(bkgId, pos);
    } catch (_) {
      // Jika gagal ambil posisi baru tapi masih ada offline queue, coba kirim queue
      if (_offlineQueue.isNotEmpty) {
        await _flushOfflineQueue(bkgId);
      }
    }
  }

  Future<void> _handlePosition(String bookingId, Position pos) async {
    if (_sending) return;
    _sending = true;
    final pt = SopTelemetryPoint(
      latitude: pos.latitude,
      longitude: pos.longitude,
      speedKmh: (pos.speed.isFinite && pos.speed > 0) ? pos.speed * 3.6 : 0,
      heading: (pos.heading.isFinite && pos.heading >= 0) ? pos.heading : 0,
      recordedAt: DateTime.now().toUtc(),
    );

    state = state.copyWith(
      lastLat: pt.latitude,
      lastLon: pt.longitude,
      isGpsDisabled: false,
    );

    try {
      final api = ref.read(poolStationApiProvider);
      if (_offlineQueue.isNotEmpty) {
        _offlineQueue.add(pt);
        await api.sendSopTelemetryHeartbeat(
          bookingId: bookingId,
          eventType: 'BACKFILL',
          points: List<SopTelemetryPoint>.from(_offlineQueue),
        );
        _offlineQueue.clear();
        await _persistOfflineQueue();
      } else {
        await api.sendSopTelemetryHeartbeat(
          bookingId: bookingId,
          eventType: 'PING',
          latitude: pt.latitude,
          longitude: pt.longitude,
          speedKmh: pt.speedKmh,
          heading: pt.heading,
        );
      }

      state = state.copyWith(
        lastPingSuccessAt: DateTime.now(),
        queuedOfflineCount: _offlineQueue.length,
        clearWarning: true,
        statusLabel:
            'GPS Terkirim · ${state.activePlateNumber ?? ""} (${state.activeBookingCode ?? ""})',
      );
    } catch (_) {
      // Blank spot / sinyal internet putus -> simpan ke offline queue lokal
      if (_offlineQueue.length < 300) {
        _offlineQueue.add(pt);
        await _persistOfflineQueue();
      }
      state = state.copyWith(
        queuedOfflineCount: _offlineQueue.length,
        warningMessage:
            'Koneksi lemah (Blank Spot): ${_offlineQueue.length} titik GPS disimpan lokal & akan otomatis dikirim (backfill) saat online.',
      );
    } finally {
      _sending = false;
    }
  }

  Future<void> _flushOfflineQueue(String bookingId) async {
    if (_offlineQueue.isEmpty || _sending) return;
    _sending = true;
    try {
      await ref.read(poolStationApiProvider).sendSopTelemetryHeartbeat(
            bookingId: bookingId,
            eventType: 'BACKFILL',
            points: List<SopTelemetryPoint>.from(_offlineQueue),
          );
      _offlineQueue.clear();
      await _persistOfflineQueue();
      state = state.copyWith(
        lastPingSuccessAt: DateTime.now(),
        queuedOfflineCount: 0,
        clearWarning: true,
      );
    } catch (_) {
      // tetap di queue
    } finally {
      _sending = false;
    }
  }

  Future<void> _reportDeviceEvent(String bookingId, String eventType) async {
    try {
      await ref.read(poolStationApiProvider).sendSopTelemetryHeartbeat(
            bookingId: bookingId,
            eventType: eventType,
            latitude: state.lastLat,
            longitude: state.lastLon,
          );
    } catch (_) {
      // best effort
    }
  }

  /// Auto-stop saat mobil masuk gerbang (RETURNED_AT_GATE) atau selesai (COMPLETED)
  Future<void> stopTracking({String reason = 'Perjalanan selesai · GPS otomatis berhenti (Privasi UU PDP)'}) async {
    final bkgId = state.activeBookingId;
    if (bkgId != null && _offlineQueue.isNotEmpty) {
      await _flushOfflineQueue(bkgId);
    }
    _teardownStreams();
    state = DriverGpsState(
      isTracking: false,
      queuedOfflineCount: _offlineQueue.length,
      statusLabel: reason,
    );
  }
}

final driverGpsTrackerProvider =
    NotifierProvider<DriverGpsTrackerNotifier, DriverGpsState>(
  DriverGpsTrackerNotifier.new,
);
