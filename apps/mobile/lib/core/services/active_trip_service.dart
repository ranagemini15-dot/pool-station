import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sop_workflow_models.dart';
import 'driver_gps_tracker_service.dart';

const String _kActiveTripsKey = 'pool_station_active_trips_v1';

class ActiveTripRecord {
  const ActiveTripRecord({
    required this.taskKind,
    required this.taskId,
    required this.code,
    required this.plateNumber,
    required this.vehicleName,
    required this.destination,
    required this.requesterName,
    required this.startedAt,
    required this.requiresGpsTracking,
    required this.stage,
  });

  /// 'POOL_BOOKING' | 'DRIVER_ASSIGNMENT'
  final String taskKind;
  final String taskId;
  final String code;
  final String plateNumber;
  final String vehicleName;
  final String destination;
  final String requesterName;
  final DateTime startedAt;
  final bool requiresGpsTracking;

  /// 'ON_TRIP' | 'AT_GATE_CHECKIN' | 'AWAITING_KEY_RETURN'
  final String stage;

  String get key => '$taskKind:$taskId';
  bool get isOnTrip => stage == 'ON_TRIP';

  Map<String, dynamic> toJson() => {
        'task_kind': taskKind,
        'task_id': taskId,
        'code': code,
        'plate_number': plateNumber,
        'vehicle_name': vehicleName,
        'destination': destination,
        'requester_name': requesterName,
        'started_at': startedAt.toUtc().toIso8601String(),
        'requires_gps_tracking': requiresGpsTracking,
        'stage': stage,
      };

  factory ActiveTripRecord.fromJson(Map<String, dynamic> json) {
    final rawStart = (json['started_at'] ?? '').toString().trim();
    return ActiveTripRecord(
      taskKind: (json['task_kind'] ?? 'POOL_BOOKING').toString(),
      taskId: (json['task_id'] ?? '').toString(),
      code: (json['code'] ?? '-').toString(),
      plateNumber: (json['plate_number'] ?? '-').toString(),
      vehicleName: (json['vehicle_name'] ?? '-').toString(),
      destination: (json['destination'] ?? '-').toString(),
      requesterName: (json['requester_name'] ?? '-').toString(),
      startedAt: DateTime.tryParse(rawStart)?.toUtc() ?? DateTime.now().toUtc(),
      requiresGpsTracking: json['requires_gps_tracking'] == true,
      stage: (json['stage'] ?? 'ON_TRIP').toString(),
    );
  }
}

/// Memformat durasi perjalanan menjadi HH:MM:SS (atau X hari HH:MM:SS bila >= 24 jam).
String formatElapsedTripDuration(DateTime startedAt, [DateTime? now]) {
  final current = (now ?? DateTime.now()).toUtc();
  final diff = current.difference(startedAt.toUtc());
  final totalSeconds = diff.inSeconds < 0 ? 0 : diff.inSeconds;

  final days = totalSeconds ~/ 86400;
  final hours = (totalSeconds % 86400) ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;

  String p2(int v) => v.toString().padLeft(2, '0');
  final hms = '${p2(hours)}:${p2(minutes)}:${p2(seconds)}';
  if (days > 0) {
    return '$days hari $hms';
  }
  return hms;
}

class ActiveTripState {
  const ActiveTripState({
    this.trips = const [],
    this.hydrated = false,
    this.tick = 0,
  });

  final List<ActiveTripRecord> trips;
  final bool hydrated;
  final int tick;

  List<ActiveTripRecord> get runningTrips =>
      trips.where((t) => t.isOnTrip).toList();

  ActiveTripRecord? find(String taskKind, String taskId) {
    final targetKey = '$taskKind:$taskId';
    for (final t in trips) {
      if (t.key == targetKey) return t;
    }
    return null;
  }

  ActiveTripState copyWith({
    List<ActiveTripRecord>? trips,
    bool? hydrated,
    int? tick,
  }) {
    return ActiveTripState(
      trips: trips ?? this.trips,
      hydrated: hydrated ?? this.hydrated,
      tick: tick ?? this.tick,
    );
  }
}

class ActiveTripNotifier extends Notifier<ActiveTripState> {
  Timer? _ticker;

  @override
  ActiveTripState build() {
    ref.onDispose(() {
      _ticker?.cancel();
      _ticker = null;
    });
    _restoreFromStorage();
    return const ActiveTripState();
  }

  void _syncTicker(List<ActiveTripRecord> trips) {
    final hasRunning = trips.any((t) => t.isOnTrip);
    if (hasRunning && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        state = state.copyWith(tick: state.tick + 1);
      });
    } else if (!hasRunning && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<void> _restoreFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kActiveTripsKey);
      final restored = <ActiveTripRecord>[];
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List<dynamic>) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              final rec = ActiveTripRecord.fromJson(item);
              if (rec.taskId.isNotEmpty && rec.isOnTrip) {
                restored.add(rec);
              }
            }
          }
        }
      }

      _syncTicker(restored);
      state = state.copyWith(trips: restored, hydrated: true);

      // Lanjutkan pelacakan GPS secara otomatis begitu aplikasi dibuka kembali.
      final gpsPoolTrip = restored
          .where((t) => t.taskKind == 'POOL_BOOKING' && t.requiresGpsTracking)
          .firstOrNull;
      if (gpsPoolTrip != null) {
        await ref.read(driverGpsTrackerProvider.notifier).startForTrip(
              bookingId: gpsPoolTrip.taskId,
              bookingCode: gpsPoolTrip.code,
              plateNumber: gpsPoolTrip.plateNumber,
            );
      }
    } catch (_) {
      state = state.copyWith(hydrated: true);
    }
  }

  Future<void> _persist(List<ActiveTripRecord> trips) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(trips.map((e) => e.toJson()).toList());
      await prefs.setString(_kActiveTripsKey, encoded);
    } catch (_) {
      // Abaikan kegagalan I/O lokal sementara.
    }
  }

  /// Sinkronkan timer perjalanan persisten dengan state backend terbaru.
  /// Otomatis mulai saat CHECKED_OUT / IN_PROGRESS, dan berhenti saat Check-In masuk pool.
  Future<void> syncFromBackend({
    required List<SopWorkflowModel> workflows,
    required List<DriverAssignmentModel> assignments,
  }) async {
    final existingMap = <String, ActiveTripRecord>{
      for (final t in state.trips) t.key: t,
    };
    final next = <ActiveTripRecord>[];

    for (final wf in workflows) {
      if (wf.isOnTrip) {
        final key = 'POOL_BOOKING:${wf.bookingId}';
        final prev = existingMap[key];
        final startTs =
            (wf.gateCheckoutAt ?? prev?.startedAt ?? DateTime.now()).toUtc();
        next.add(
          ActiveTripRecord(
            taskKind: 'POOL_BOOKING',
            taskId: wf.bookingId,
            code: wf.bookingCode,
            plateNumber: wf.plateNumber,
            vehicleName: wf.vehicleName,
            destination: wf.destination,
            requesterName: wf.requesterName,
            startedAt: startTs,
            requiresGpsTracking: wf.requiresGpsTracking,
            stage: 'ON_TRIP',
          ),
        );
      }
    }

    for (final da in assignments) {
      if (da.isInProgress) {
        final key = 'DRIVER_ASSIGNMENT:${da.id}';
        final prev = existingMap[key];
        final startTs =
            (prev?.startedAt ?? DateTime.now()).toUtc();
        next.add(
          ActiveTripRecord(
            taskKind: 'DRIVER_ASSIGNMENT',
            taskId: da.id,
            code: da.assignmentCode,
            plateNumber: da.vehicleNote,
            vehicleName: 'Non-Pool Direksi',
            destination: da.destination,
            requesterName: da.requesterName,
            startedAt: startTs,
            requiresGpsTracking: false,
            stage: 'ON_TRIP',
          ),
        );
      }
    }

    _syncTicker(next);
    state = state.copyWith(trips: next, hydrated: true);
    await _persist(next);
  }

  Future<void> recordAssignmentStarted(DriverAssignmentModel da) async {
    final next = [
      ...state.trips.where((t) => t.key != 'DRIVER_ASSIGNMENT:${da.id}'),
      ActiveTripRecord(
        taskKind: 'DRIVER_ASSIGNMENT',
        taskId: da.id,
        code: da.assignmentCode,
        plateNumber: da.vehicleNote,
        vehicleName: 'Non-Pool Direksi',
        destination: da.destination,
        requesterName: da.requesterName,
        startedAt: DateTime.now().toUtc(),
        requiresGpsTracking: false,
        stage: 'ON_TRIP',
      ),
    ];
    _syncTicker(next);
    state = state.copyWith(trips: next, hydrated: true);
    await _persist(next);
  }

  Future<void> stopTrip(String taskKind, String taskId) async {
    final targetKey = '$taskKind:$taskId';
    final next = state.trips.where((t) => t.key != targetKey).toList();
    _syncTicker(next);
    state = state.copyWith(trips: next, hydrated: true);
    await _persist(next);
  }
}

final activeTripProvider =
    NotifierProvider<ActiveTripNotifier, ActiveTripState>(
  ActiveTripNotifier.new,
);
