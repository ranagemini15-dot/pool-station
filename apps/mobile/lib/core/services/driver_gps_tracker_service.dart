import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sop_workflow_models.dart';
import '../network/pool_station_api.dart';
import '../storage/offline_db.dart';

const String _kOfflineQueueKey = 'sop_gps_offline_queue_v2';
const int _kMaxOfflineQueueSize = 300;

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
    this.isServiceDisabled = false,
    this.isPermissionDeniedForever = false,
    this.lastAutoStoppedBookingId,
    this.autoStopSignal = 0,
    this.trackingDisabledByPolicy = false,
    this.watchdogMode = 'SHADOW_LOG_ONLY',
    this.pingMovingSec = 30,
    this.pingIdleSec = 180,
    this.policyReasonLabel,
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
  final bool isServiceDisabled;
  final bool isPermissionDeniedForever;
  final String? lastAutoStoppedBookingId;
  final int autoStopSignal;
  final bool trackingDisabledByPolicy;
  final String watchdogMode;
  final int pingMovingSec;
  final int pingIdleSec;
  final String? policyReasonLabel;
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
    bool? isServiceDisabled,
    bool? isPermissionDeniedForever,
    String? lastAutoStoppedBookingId,
    int? autoStopSignal,
    bool? trackingDisabledByPolicy,
    String? watchdogMode,
    int? pingMovingSec,
    int? pingIdleSec,
    String? policyReasonLabel,
    bool clearPolicyReason = false,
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
      isServiceDisabled: isServiceDisabled ?? this.isServiceDisabled,
      isPermissionDeniedForever:
          isPermissionDeniedForever ?? this.isPermissionDeniedForever,
      lastAutoStoppedBookingId:
          lastAutoStoppedBookingId ?? this.lastAutoStoppedBookingId,
      autoStopSignal: autoStopSignal ?? this.autoStopSignal,
      trackingDisabledByPolicy:
          trackingDisabledByPolicy ?? this.trackingDisabledByPolicy,
      watchdogMode: watchdogMode ?? this.watchdogMode,
      pingMovingSec: pingMovingSec ?? this.pingMovingSec,
      pingIdleSec: pingIdleSec ?? this.pingIdleSec,
      policyReasonLabel: clearPolicyReason
          ? null
          : (policyReasonLabel ?? this.policyReasonLabel),
      statusLabel: statusLabel ?? this.statusLabel,
    );
  }
}

class DriverGpsTrackerNotifier extends Notifier<DriverGpsState> {
  StreamSubscription<Position>? _posSub;
  StreamSubscription<ServiceStatus>? _svcSub;
  Timer? _heartbeatTimer;
  DateTime? _lastStreamFixAt;
  double _lastSpeedKmh = 0;
  bool _sending = false;
  final List<SopTelemetryPoint> _offlineQueue = <SopTelemetryPoint>[];
  final Battery _battery = Battery();

  Future<({int? level, bool? isCharging})> _readBatteryInfo() async {
    try {
      final level = await _battery.batteryLevel;
      final bState = await _battery.batteryState;
      final charging =
          bState == BatteryState.charging || bState == BatteryState.full;
      return (level: level.clamp(0, 100), isCharging: charging);
    } catch (_) {
      return (level: null, isCharging: null);
    }
  }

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
    _lastStreamFixAt = null;
  }

  int _queueCountFor(String? bookingId) {
    if (bookingId == null || bookingId.isEmpty) return _offlineQueue.length;
    return _offlineQueue.where((p) => p.bookingId == bookingId).length;
  }

  Future<void> _restoreOfflineQueue() async {
    try {
      // Migrasi satu kali dari SharedPreferences lama ke SQLite offline_gps_buffer
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kOfflineQueueKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List<dynamic>) {
          final cutoff = DateTime.now().toUtc().subtract(const Duration(days: 2));
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              final pt = SopTelemetryPoint.fromJson(item);
              if (pt.bookingId != null &&
                  pt.bookingId!.isNotEmpty &&
                  pt.recordedAt.isAfter(cutoff)) {
                await OfflineDb.instance.insertGpsPoint(
                  bookingId: pt.bookingId!,
                  lat: pt.latitude,
                  lon: pt.longitude,
                  speed: pt.speedKmh,
                  eventType: 'PING',
                  recordedAt: pt.recordedAt,
                );
              }
            }
          }
        }
        await prefs.remove(_kOfflineQueueKey);
      }

      final rows = await OfflineDb.instance.listUnsyncedGpsBatch(limit: _kMaxOfflineQueueSize);
      _offlineQueue.clear();
      for (final r in rows) {
        _offlineQueue.add(
          SopTelemetryPoint(
            bookingId: r.bookingId,
            latitude: r.lat,
            longitude: r.lon,
            speedKmh: r.speed ?? 0,
            heading: 0,
            batteryLevel: r.batteryLevel,
            isCharging: r.isCharging,
            isMockLocation: r.isMockLocation,
            recordedAt: DateTime.tryParse(r.recordedAt)?.toUtc() ?? DateTime.now().toUtc(),
          ),
        );
      }
      state = state.copyWith(
        queuedOfflineCount: _queueCountFor(state.activeBookingId),
      );
    } catch (_) {
      // Abaikan korupsi storage lokal.
    }
  }

  Future<void> _persistOfflineQueue() async {
    // Sinkronisasi utama kini tersimpan langsung di SQLite offline_gps_buffer.
  }

  Future<void> _enqueueOfflinePoint(SopTelemetryPoint pt) async {
    if (pt.bookingId == null || pt.bookingId!.isEmpty) return;
    if (_offlineQueue.length >= _kMaxOfflineQueueSize) {
      _offlineQueue.removeAt(0);
    }
    _offlineQueue.add(pt);
    try {
      await OfflineDb.instance.insertGpsPoint(
        bookingId: pt.bookingId!,
        lat: pt.latitude,
        lon: pt.longitude,
        speed: pt.speedKmh,
        batteryLevel: pt.batteryLevel,
        isCharging: pt.isCharging,
        isMockLocation: pt.isMockLocation,
        eventType: 'PING',
        recordedAt: pt.recordedAt,
      );
    } catch (_) {}
    state = state.copyWith(
      queuedOfflineCount: _queueCountFor(state.activeBookingId),
    );
  }

  Future<void> openLocationSettings() async {
    try {
      await Geolocator.openLocationSettings();
    } catch (_) {
      // Platform tidak mendukung
    }
  }

  Future<void> openAppSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {
      // Platform tidak mendukung
    }
  }

  Future<bool> ensureLocationReady() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      state = state.copyWith(
        isGpsDisabled: true,
        isServiceDisabled: true,
        isPermissionDeniedForever: false,
        warningMessage:
            'Layanan GPS perangkat mati! Nyalakan Lokasi segera agar tidak terkena peringatan audit 10 menit.',
      );
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      state = state.copyWith(
        isGpsDisabled: true,
        isServiceDisabled: false,
        isPermissionDeniedForever: true,
        warningMessage:
            'Izin lokasi diblokir permanen. Buka Pengaturan Aplikasi untuk mengizinkan Lokasi Pool Station.',
      );
      return false;
    }
    if (permission == LocationPermission.denied) {
      state = state.copyWith(
        isGpsDisabled: true,
        isServiceDisabled: false,
        isPermissionDeniedForever: false,
        warningMessage:
            'Izin lokasi ditolak. Aktifkan izin Lokasi untuk Pool Station agar pelacakan perjalanan berjalan.',
      );
      return false;
    }

    state = state.copyWith(
      isGpsDisabled: false,
      isServiceDisabled: false,
      isPermissionDeniedForever: false,
      clearWarning: true,
    );
    return true;
  }

  /// Auto-start saat perjalanan aktif sesuai kebijakan 3 lapis Admin (/geo/tracking-config + cache SQLite)
  Future<void> startForTrip({
    required String bookingId,
    required String bookingCode,
    required String plateNumber,
    String? vehicleId,
    String? driverMode,
  }) async {
    final cacheKey =
        '${(vehicleId ?? '').isNotEmpty ? vehicleId : 'any'}:${(driverMode ?? '').isNotEmpty ? driverMode!.toUpperCase() : 'INTERNAL_DRIVER'}';
    TrackingConfigModel cfg = const TrackingConfigModel();
    try {
      cfg = await ref.read(poolStationApiProvider).getTrackingConfig(
            vehicleId: vehicleId,
            driverMode: driverMode,
          );
      await OfflineDb.instance.saveTrackingConfigCache(cacheKey, cfg.toJson());
    } catch (_) {
      final cached = await OfflineDb.instance.getTrackingConfigCache(cacheKey);
      if (cached != null) {
        cfg = TrackingConfigModel.fromJson(cached);
      }
    }

    if (!cfg.trackingActive) {
      _teardownStreams();
      state = state.copyWith(
        isTracking: false,
        clearBooking: true,
        clearWarning: true,
        trackingDisabledByPolicy: true,
        watchdogMode: 'OFF',
        policyReasonLabel: cfg.reasonLabel.isNotEmpty
            ? cfg.reasonLabel
            : 'Pelacakan GPS nonaktif sesuai kebijakan Admin',
        statusLabel: 'Pelacakan GPS nonaktif sesuai kebijakan Admin',
      );
      return;
    }

    if (state.isTracking &&
        state.activeBookingId == bookingId &&
        state.pingMovingSec == cfg.pingMovingSec &&
        state.pingIdleSec == cfg.pingIdleSec &&
        state.watchdogMode == cfg.watchdogMode) {
      return;
    }

    final modeLabel = cfg.watchdogMode == 'SHADOW_LOG_ONLY'
        ? 'GPS Aktif (Mode Uji Coba) · $plateNumber ($bookingCode)'
        : 'GPS Aktif · $plateNumber ($bookingCode)';

    _teardownStreams();
    state = state.copyWith(
      isTracking: true,
      activeBookingId: bookingId,
      activeBookingCode: bookingCode,
      activePlateNumber: plateNumber,
      lastPingSuccessAt: DateTime.now(),
      queuedOfflineCount: _queueCountFor(bookingId),
      trackingDisabledByPolicy: false,
      watchdogMode: cfg.watchdogMode,
      pingMovingSec: cfg.pingMovingSec,
      pingIdleSec: cfg.pingIdleSec,
      policyReasonLabel: cfg.reasonLabel,
      statusLabel: modeLabel,
      clearWarning: true,
    );

    final ready = await ensureLocationReady();
    if (!ready) {
      if (cfg.watchdogMode == 'STRICT_ALERT') {
        await _reportDeviceEvent(bookingId, 'GPS_DISABLED');
      }
    } else {
      _attachStreams(bookingId, bookingCode, plateNumber, cfg);
      await pingNow();
    }

    // Watchdog dinamis hemat baterai (pakai pingMovingSec vs pingIdleSec pada _onPeriodicTick).
    _heartbeatTimer = Timer.periodic(
      Duration(seconds: cfg.pingMovingSec.clamp(10, 600)),
      (_) => _onPeriodicTick(),
    );
  }

  void _attachStreams(
    String bookingId,
    String bookingCode,
    String plateNumber,
    TrackingConfigModel cfg,
  ) {
    final activeLabel = cfg.watchdogMode == 'SHADOW_LOG_ONLY'
        ? 'GPS Aktif (Mode Uji Coba) · $plateNumber ($bookingCode)'
        : 'GPS Aktif · $plateNumber ($bookingCode)';
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      try {
        _svcSub = Geolocator.getServiceStatusStream().listen((svcStatus) {
          if (svcStatus == ServiceStatus.disabled) {
            state = state.copyWith(
              isGpsDisabled: true,
              isServiceDisabled: true,
              warningMessage: cfg.watchdogMode == 'STRICT_ALERT'
                  ? 'PERINGATAN: GPS perangkat dimatikan saat perjalanan aktif! Kejadian ini dicatat ke audit.'
                  : 'GPS perangkat sedang mati (Mode Uji Coba — tanpa penalti).',
              statusLabel: 'GPS MATI — Aktifkan segera!',
            );
            if (cfg.watchdogMode == 'STRICT_ALERT') {
              _reportDeviceEvent(bookingId, 'GPS_DISABLED');
            }
          } else {
            state = state.copyWith(
              isGpsDisabled: false,
              isServiceDisabled: false,
              clearWarning: true,
              statusLabel: activeLabel,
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
        intervalDuration: Duration(seconds: cfg.pingMovingSec.clamp(10, 600)),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: cfg.watchdogMode == 'SHADOW_LOG_ONLY'
              ? 'Pool Station — GPS Aktif (Mode Uji Coba)'
              : 'Pool Station — Perjalanan Aktif',
          notificationText:
              'Melacak unit $plateNumber ($bookingCode) · Auto-stop saat masuk pool',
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
        _lastStreamFixAt = DateTime.now();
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

    if (state.watchdogMode == 'STRICT_ALERT' && state.silentMinutes >= 10) {
      state = state.copyWith(
        warningMessage:
            'PERINGATAN: Lokasi kendaraan tidak terdeteksi >= ${state.silentMinutes} menit. Pastikan GPS & internet aktif untuk audit.',
      );
    }

    // Jika ada titik offline milik booking ini, flush dulu tanpa memaksa GPS hardware fix baru.
    if (_queueCountFor(bkgId) > 0) {
      await _flushOfflineQueue(bkgId);
      if (!state.isTracking) return;
    }

    // Interval dinamis: pingMovingSec saat bergerak (> 5 km/jam), pingIdleSec saat diam.
    final dynamicGap = _lastSpeedKmh > 5
        ? Duration(seconds: state.pingMovingSec.clamp(10, 600))
        : Duration(seconds: state.pingIdleSec.clamp(15, 3600));
    final lastFix = _lastStreamFixAt;
    if (lastFix != null && DateTime.now().difference(lastFix) < dynamicGap) {
      return;
    }

    await pingNow();
  }

  Future<void> pingNow() async {
    final bkgId = state.activeBookingId;
    if (!state.isTracking || bkgId == null) return;

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      state = state.copyWith(
        isGpsDisabled: true,
        isServiceDisabled: true,
        warningMessage:
            'PERINGATAN: GPS perangkat mati saat perjalanan berlangsung!',
      );
      await _reportDeviceEvent(bkgId, 'GPS_DISABLED');
      return;
    }

    if (_sending) return;

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      _lastStreamFixAt = DateTime.now();
      await _handlePosition(bkgId, pos);
    } catch (_) {
      if (_queueCountFor(bkgId) > 0) {
        await _flushOfflineQueue(bkgId);
      }
    }
  }

  Future<bool> _handleAutoStopIfNeeded(
    String bookingId,
    Map<String, dynamic> response,
  ) async {
    if (response['should_stop_gps'] == true) {
      // Hapus sisa queue milik booking yang sudah masuk gerbang agar tidak dikirim ulang.
      _offlineQueue.removeWhere((p) => p.bookingId == bookingId);
      try {
        await OfflineDb.instance.deleteGpsRowsForBooking(bookingId);
      } catch (_) {}
      _teardownStreams();
      state = DriverGpsState(
        isTracking: false,
        queuedOfflineCount: _offlineQueue.length,
        lastAutoStoppedBookingId: bookingId,
        autoStopSignal: state.autoStopSignal + 1,
        statusLabel:
            'Mobil masuk gerbang — GPS berhenti otomatis (SOP v2.7)',
      );
      return true;
    }
    return false;
  }

  Future<void> _handlePosition(String bookingId, Position pos) async {
    final bat = await _readBatteryInfo();
    final speedKmh = (pos.speed.isFinite && pos.speed > 0) ? pos.speed * 3.6 : 0.0;
    _lastSpeedKmh = speedKmh;
    final pt = SopTelemetryPoint(
      bookingId: bookingId,
      latitude: pos.latitude,
      longitude: pos.longitude,
      speedKmh: speedKmh,
      heading: (pos.heading.isFinite && pos.heading >= 0) ? pos.heading : 0,
      batteryLevel: bat.level,
      isCharging: bat.isCharging,
      isMockLocation: pos.isMocked,
      recordedAt: DateTime.now().toUtc(),
    );

    state = state.copyWith(
      lastLat: pt.latitude,
      lastLon: pt.longitude,
      isGpsDisabled: false,
      isServiceDisabled: false,
    );

    // Jangan buang titik GPS saat request sebelumnya masih berjalan.
    if (_sending) {
      await _enqueueOfflinePoint(pt);
      return;
    }

    _sending = true;
    try {
      final api = ref.read(poolStationApiProvider);
      final bookingPoints =
          _offlineQueue.where((p) => p.bookingId == bookingId).toList();
      Map<String, dynamic> res;

      if (bookingPoints.isNotEmpty) {
        bookingPoints.add(pt);
        res = await api.sendSopTelemetryHeartbeat(
          bookingId: bookingId,
          eventType: 'BACKFILL',
          points: bookingPoints,
        );
        _offlineQueue.removeWhere((p) => p.bookingId == bookingId);
        await _persistOfflineQueue();
      } else {
        res = await api.sendSopTelemetryHeartbeat(
          bookingId: bookingId,
          eventType: 'PING',
          latitude: pt.latitude,
          longitude: pt.longitude,
          speedKmh: pt.speedKmh,
          heading: pt.heading,
          batteryLevel: pt.batteryLevel,
          isCharging: pt.isCharging,
          isMockLocation: pt.isMockLocation,
        );
      }

      if (await _handleAutoStopIfNeeded(bookingId, res)) {
        return;
      }

      state = state.copyWith(
        lastPingSuccessAt: DateTime.now(),
        queuedOfflineCount: _queueCountFor(bookingId),
        clearWarning: true,
        statusLabel:
            'GPS Terkirim · ${state.activePlateNumber ?? ""} (${state.activeBookingCode ?? ""})',
      );
    } catch (_) {
      await _enqueueOfflinePoint(pt);
      state = state.copyWith(
        warningMessage:
            'Koneksi lemah (Blank Spot): ${_queueCountFor(bookingId)} titik GPS disimpan lokal & akan otomatis dikirim (backfill) saat online.',
      );
    } finally {
      _sending = false;
    }
  }

  Future<void> _flushOfflineQueue(String bookingId) async {
    final bookingPoints =
        _offlineQueue.where((p) => p.bookingId == bookingId).toList();
    if (bookingPoints.isEmpty || _sending) return;

    _sending = true;
    try {
      final res = await ref
          .read(poolStationApiProvider)
          .sendSopTelemetryHeartbeat(
            bookingId: bookingId,
            eventType: 'BACKFILL',
            points: bookingPoints,
          );
      _offlineQueue.removeWhere((p) => p.bookingId == bookingId);
      await _persistOfflineQueue();

      if (await _handleAutoStopIfNeeded(bookingId, res)) {
        return;
      }

      state = state.copyWith(
        lastPingSuccessAt: DateTime.now(),
        queuedOfflineCount: _queueCountFor(bookingId),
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
      final bat = await _readBatteryInfo();
      final res = await ref
          .read(poolStationApiProvider)
          .sendSopTelemetryHeartbeat(
            bookingId: bookingId,
            eventType: eventType,
            latitude: state.lastLat,
            longitude: state.lastLon,
            batteryLevel: bat.level,
            isCharging: bat.isCharging,
          );
      await _handleAutoStopIfNeeded(bookingId, res);
    } catch (_) {
      // best effort
    }
  }

  /// Auto-stop saat mobil masuk gerbang (RETURNED_AT_GATE) atau selesai (COMPLETED)
  Future<void> stopTracking({
    String reason =
        'Perjalanan selesai · GPS otomatis berhenti (Privasi UU PDP)',
  }) async {
    final bkgId = state.activeBookingId;
    if (bkgId != null && _queueCountFor(bkgId) > 0) {
      await _flushOfflineQueue(bkgId);
    }
    _teardownStreams();
    state = DriverGpsState(
      isTracking: false,
      queuedOfflineCount: _offlineQueue.length,
      lastAutoStoppedBookingId: state.lastAutoStoppedBookingId,
      autoStopSignal: state.autoStopSignal,
      statusLabel: reason,
    );
  }

  /// Bersihkan label idle sisa logout saat pengguna baru masuk kembali.
  void resetIdleStatus() {
    if (state.isTracking) return;
    state = state.copyWith(
      clearWarning: true,
      statusLabel: 'Siaga (GPS non-aktif di luar perjalanan)',
    );
  }
}

final driverGpsTrackerProvider =
    NotifierProvider<DriverGpsTrackerNotifier, DriverGpsState>(
  DriverGpsTrackerNotifier.new,
);
