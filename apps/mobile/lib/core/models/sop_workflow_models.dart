import 'dart:convert';
import 'dart:typed_data';

typedef SopJsonMap = Map<String, dynamic>;

SopJsonMap _sopMap(dynamic v) {
  if (v is SopJsonMap) return v;
  return const <String, dynamic>{};
}

List<SopJsonMap> _sopMapList(dynamic v) {
  final out = <SopJsonMap>[];
  if (v is List<dynamic>) {
    for (final item in v) {
      if (item is SopJsonMap) out.add(item);
    }
  }
  return out;
}

String _sopStr(dynamic v, [String fallback = '']) {
  final s = (v ?? '').toString().trim();
  return s.isEmpty ? fallback : s;
}

String? _sopOptStr(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

int _sopInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse((v ?? '').toString()) ?? 0;
}

int? _sopOptInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

double? _sopOptDouble(dynamic v) {
  if (v == null) return null;
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

DateTime? _sopDate(dynamic v) {
  if (v is String && v.trim().isNotEmpty) {
    return DateTime.tryParse(v.trim());
  }
  return null;
}

class SopChecklistItemModel {
  const SopChecklistItemModel({
    required this.code,
    required this.label,
    required this.isRequired,
  });

  final String code;
  final String label;
  final bool isRequired;

  factory SopChecklistItemModel.fromJson(SopJsonMap json) {
    return SopChecklistItemModel(
      code: _sopStr(json['code']),
      label: _sopStr(json['label']),
      isRequired: json['is_required'] == true,
    );
  }
}

class SopWorkflowModel {
  const SopWorkflowModel({
    required this.bookingId,
    required this.bookingCode,
    required this.bookingStatus,
    required this.sopStage,
    required this.approvalTrack,
    required this.isOutOfTown,
    required this.requiresGpsTracking,
    required this.tripPurpose,
    required this.driverMode,
    required this.destination,
    required this.requesterName,
    required this.requesterDepartment,
    this.requesterPhone,
    this.passengerCount = 1,
    this.pickupPoolName,
    this.returnPoolName,
    this.notes,
    this.overrideReason,
    this.internalDriverName,
    required this.vehicleId,
    required this.plateNumber,
    required this.vehicleName,
    required this.vehicleQrCode,
    required this.vehicleCategory,
    required this.lastOdometerKm,
    required this.keyCustodyLocation,
    required this.keyReturnTimeoutMinutes,
    required this.gpsOfflineIncidentsCount,
    required this.checklistItems,
    this.isEmergency = false,
    this.driverAckStatus = 'PENDING',
    this.driverAckAt,
    this.driverAppealCategory,
    this.driverAppealReason,
    this.startTime,
    this.endTime,
    this.gatePassQr,
    this.qrImageDataUrl,
    this.preCheckoutCompletedAt,
    this.preCheckoutOdometerKm,
    this.preCheckoutFuelPct,
    this.preCheckoutEtollBalance,
    this.preCheckoutGraceMinutes = 60,
    this.preCheckoutEarliestAt,
    this.canStartPreCheckout = true,
    this.preCheckoutLockedReason,
    this.canStartPostCheckin = false,
    this.gateCheckoutAt,
    this.gateReturnedAt,
    this.postCheckinCompletedAt,
    this.postCheckinOdometerKm,
    this.postCheckinEtollBalance,
    this.keysReturnedAt,
    this.lastTelemetryAt,
  });

  final String bookingId;
  final String bookingCode;
  final String bookingStatus;
  final String sopStage;
  final String approvalTrack;
  final bool isOutOfTown;
  final bool requiresGpsTracking;
  final String tripPurpose;
  final String driverMode;
  final String destination;
  final DateTime? startTime;
  final DateTime? endTime;
  final String requesterName;
  final String requesterDepartment;
  final String? requesterPhone;
  final int passengerCount;
  final String? pickupPoolName;
  final String? returnPoolName;
  final String? notes;
  final String? overrideReason;
  final String? internalDriverName;
  final String vehicleId;
  final String plateNumber;
  final String vehicleName;
  final String vehicleQrCode;
  final String vehicleCategory;
  final int lastOdometerKm;
  final String keyCustodyLocation;
  final int keyReturnTimeoutMinutes;
  final String? gatePassQr;
  final String? qrImageDataUrl;
  final DateTime? preCheckoutCompletedAt;
  final int? preCheckoutOdometerKm;
  final int? preCheckoutFuelPct;
  final double? preCheckoutEtollBalance;
  final int preCheckoutGraceMinutes;
  final DateTime? preCheckoutEarliestAt;
  final bool canStartPreCheckout;
  final String? preCheckoutLockedReason;
  final bool canStartPostCheckin;
  final DateTime? gateCheckoutAt;
  final DateTime? gateReturnedAt;
  final DateTime? postCheckinCompletedAt;
  final int? postCheckinOdometerKm;
  final double? postCheckinEtollBalance;
  final DateTime? keysReturnedAt;
  final DateTime? lastTelemetryAt;
  final int gpsOfflineIncidentsCount;
  final bool isEmergency;
  final String driverAckStatus;
  final DateTime? driverAckAt;
  final String? driverAppealCategory;
  final String? driverAppealReason;
  final List<SopChecklistItemModel> checklistItems;

  bool get needsDriverAck =>
      (bookingStatus == 'APPROVED' || bookingStatus == 'CHECKED_OUT') &&
      driverAckStatus == 'PENDING';
  bool get isDriverConfirmed => driverAckStatus == 'CONFIRMED';
  bool get isDriverAppealed => driverAckStatus == 'APPEALED';
  bool get isScheduledDayReached {
    if (isEmergency || startTime == null) return true;
    final now = DateTime.now();
    final st = startTime!.toLocal();
    final todayNum = now.year * 10000 + now.month * 100 + now.day;
    final startNum = st.year * 10000 + st.month * 100 + st.day;
    return todayNum >= startNum;
  }

  /// Setelah supir konfirmasi & belum hari-H jadwal: status Terjadwalkan & terkunci.
  bool get isScheduledLocked =>
      bookingStatus == 'APPROVED' &&
      preCheckoutCompletedAt == null &&
      isDriverConfirmed &&
      !canStartPreCheckout;

  /// Siap menekan tombol Mulai Tugas (Hari-H bertemu & sudah konfirmasi, atau Break-Glass).
  bool get isReadyToStartTask =>
      bookingStatus == 'APPROVED' &&
      preCheckoutCompletedAt == null &&
      (isEmergency || (isDriverConfirmed && canStartPreCheckout));

  bool get canAppeal =>
      bookingStatus == 'APPROVED' &&
      preCheckoutCompletedAt == null &&
      driverAckStatus != 'APPEAL_APPROVED';

  bool get needsPreCheckout =>
      bookingStatus == 'APPROVED' && preCheckoutCompletedAt == null;

  bool get readyForGate =>
      bookingStatus == 'APPROVED' && preCheckoutCompletedAt != null;

  bool get isOnTrip =>
      bookingStatus == 'CHECKED_OUT' && gateReturnedAt == null;

  bool get needsPostCheckin =>
      bookingStatus == 'CHECKED_OUT' &&
      gateReturnedAt != null &&
      postCheckinCompletedAt == null;

  bool get awaitingKeyHandover =>
      bookingStatus == 'CHECKED_OUT' &&
      postCheckinCompletedAt != null &&
      keysReturnedAt == null;

  Uint8List? get qrImageBytes {
    final raw = (qrImageDataUrl ?? '').trim();
    if (raw.isEmpty) return null;
    final commaIdx = raw.indexOf(',');
    final b64 = commaIdx >= 0 ? raw.substring(commaIdx + 1) : raw;
    try {
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  factory SopWorkflowModel.fromJson(SopJsonMap json) {
    return SopWorkflowModel(
      bookingId: _sopStr(json['booking_id']),
      bookingCode: _sopStr(json['booking_code']),
      bookingStatus: _sopStr(json['booking_status']),
      sopStage: _sopStr(json['sop_stage'], 'REQUESTED'),
      approvalTrack: _sopStr(json['approval_track'], 'FAST_TRACK_GA'),
      isOutOfTown: json['is_out_of_town'] == true,
      requiresGpsTracking: json['requires_gps_tracking'] == true,
      tripPurpose: _sopStr(json['trip_purpose'], 'OPERASIONAL'),
      driverMode: _sopStr(json['driver_mode'], 'INTERNAL_DRIVER'),
      destination: _sopStr(json['destination'], '-'),
      startTime: _sopDate(json['start_time']),
      endTime: _sopDate(json['end_time']),
      requesterName: _sopStr(json['requester_name'], '-'),
      requesterDepartment: _sopStr(json['requester_department'], '-'),
      requesterPhone: _sopOptStr(json['requester_phone']),
      passengerCount: () {
        final v = _sopInt(json['passenger_count']);
        return v > 0 ? v : 1;
      }(),
      pickupPoolName: _sopOptStr(json['pickup_pool_name']),
      returnPoolName: _sopOptStr(json['return_pool_name']),
      notes: _sopOptStr(json['notes']),
      overrideReason: _sopOptStr(json['override_reason']),
      internalDriverName: _sopOptStr(json['internal_driver_name']),
      vehicleId: _sopStr(json['vehicle_id']),
      plateNumber: _sopStr(json['plate_number'], '-'),
      vehicleName: _sopStr(json['vehicle_name'], '-'),
      vehicleQrCode: _sopStr(json['vehicle_qr_code']),
      vehicleCategory: _sopStr(json['vehicle_category'], 'MPV'),
      lastOdometerKm: _sopInt(json['last_odometer_km']),
      keyCustodyLocation: _sopStr(json['key_custody_location'], 'SECURITY_POST'),
      keyReturnTimeoutMinutes: () {
        final v = _sopInt(json['key_return_timeout_minutes']);
        return v > 0 ? v : 30;
      }(),
      gatePassQr: _sopOptStr(json['gate_pass_qr']),
      qrImageDataUrl: _sopOptStr(json['qr_image_data_url']),
      preCheckoutCompletedAt: _sopDate(json['pre_checkout_completed_at']),
      preCheckoutOdometerKm: _sopOptInt(json['pre_checkout_odometer_km']),
      preCheckoutFuelPct: _sopOptInt(json['pre_checkout_fuel_pct']),
      preCheckoutEtollBalance: _sopOptDouble(json['pre_checkout_etoll_balance']),
      preCheckoutGraceMinutes: () {
        final v = json['pre_checkout_grace_minutes'];
        if (v == null) return 60;
        return _sopInt(v);
      }(),
      preCheckoutEarliestAt: _sopDate(json['pre_checkout_earliest_at']),
      canStartPreCheckout: () {
        if (json.containsKey('can_start_pre_checkout')) {
          return json['can_start_pre_checkout'] == true;
        }
        if (_sopStr(json['booking_status']) != 'APPROVED' ||
            _sopDate(json['pre_checkout_completed_at']) != null) {
          return false;
        }
        if (json['is_emergency'] == true) return true;
        final st = _sopDate(json['start_time']);
        if (st == null) return true;
        return !DateTime.now().isBefore(st.subtract(const Duration(minutes: 60)));
      }(),
      preCheckoutLockedReason: _sopOptStr(json['pre_checkout_locked_reason']),
      canStartPostCheckin: () {
        if (json.containsKey('can_start_post_checkin')) {
          return json['can_start_post_checkin'] == true;
        }
        return _sopStr(json['booking_status']) == 'CHECKED_OUT' &&
            _sopDate(json['gate_returned_at']) != null &&
            _sopDate(json['post_checkin_completed_at']) == null;
      }(),
      gateCheckoutAt: _sopDate(json['gate_checkout_at']),
      gateReturnedAt: _sopDate(json['gate_returned_at']),
      postCheckinCompletedAt: _sopDate(json['post_checkin_completed_at']),
      postCheckinOdometerKm: _sopOptInt(json['post_checkin_odometer_km']),
      postCheckinEtollBalance: _sopOptDouble(json['post_checkin_etoll_balance']),
      keysReturnedAt: _sopDate(json['keys_returned_at']),
      lastTelemetryAt: _sopDate(json['last_telemetry_at']),
      gpsOfflineIncidentsCount: _sopInt(json['gps_offline_incidents_count']),
      isEmergency: json['is_emergency'] == true,
      driverAckStatus: _sopStr(json['driver_ack_status'], 'PENDING').toUpperCase(),
      driverAckAt: _sopDate(json['driver_ack_at']),
      driverAppealCategory: _sopOptStr(json['driver_appeal_category']),
      driverAppealReason: _sopOptStr(json['driver_appeal_reason']),
      checklistItems: _sopMapList(json['checklist_items'])
          .map(SopChecklistItemModel.fromJson)
          .toList(),
    );
  }
}

class SopComplianceLogModel {
  const SopComplianceLogModel({
    required this.id,
    required this.violationType,
    required this.severity,
    required this.silenceMinutes,
    required this.auditStatus,
    this.bookingId,
    this.detectedAt,
    this.userExplanation,
    this.reviewNotes,
  });

  final String id;
  final String? bookingId;
  final String violationType;
  final String severity;
  final int silenceMinutes;
  final DateTime? detectedAt;
  final String? userExplanation;
  final String auditStatus;
  final String? reviewNotes;

  factory SopComplianceLogModel.fromJson(SopJsonMap json) {
    return SopComplianceLogModel(
      id: _sopStr(json['id']),
      bookingId: _sopOptStr(json['booking_id']),
      violationType: _sopStr(json['violation_type']),
      severity: _sopStr(json['severity'], 'HIGH'),
      silenceMinutes: _sopInt(json['silence_minutes']),
      detectedAt: _sopDate(json['detected_at']),
      userExplanation: _sopOptStr(json['user_explanation']),
      auditStatus: _sopStr(json['audit_status'], 'OPEN'),
      reviewNotes: _sopOptStr(json['review_notes']),
    );
  }
}

class SopComplianceSummaryModel {
  const SopComplianceSummaryModel({
    required this.userId,
    required this.windowDays,
    required this.totalGpsViolations,
    required this.openViolations,
    required this.blankSpotExcusedCount,
    required this.keyOverdueCount,
    required this.requiresTwoStepEscalate,
    required this.recentIncidents,
  });

  final String userId;
  final int windowDays;
  final int totalGpsViolations;
  final int openViolations;
  final int blankSpotExcusedCount;
  final int keyOverdueCount;
  final bool requiresTwoStepEscalate;
  final List<SopComplianceLogModel> recentIncidents;

  factory SopComplianceSummaryModel.fromJson(SopJsonMap json) {
    final map = _sopMap(json);
    return SopComplianceSummaryModel(
      userId: _sopStr(map['user_id']),
      windowDays: _sopInt(map['window_days']),
      totalGpsViolations: _sopInt(map['total_gps_violations']),
      openViolations: _sopInt(map['open_violations']),
      blankSpotExcusedCount: _sopInt(map['blank_spot_excused_count']),
      keyOverdueCount: _sopInt(map['key_overdue_count']),
      requiresTwoStepEscalate: map['requires_two_step_escalate'] == true,
      recentIncidents: _sopMapList(map['recent_incidents'])
          .map(SopComplianceLogModel.fromJson)
          .toList(),
    );
  }
}

class SopTelemetryPoint {
  const SopTelemetryPoint({
    required this.latitude,
    required this.longitude,
    required this.speedKmh,
    required this.heading,
    required this.recordedAt,
    this.bookingId,
    this.batteryLevel,
    this.isCharging,
    this.isMockLocation,
  });

  final double latitude;
  final double longitude;
  final double speedKmh;
  final double heading;
  final DateTime recordedAt;
  final String? bookingId;
  final int? batteryLevel;
  final bool? isCharging;
  final bool? isMockLocation;

  SopJsonMap toJson({bool includeBookingId = false}) {
    return <String, dynamic>{
      'latitude': latitude,
      'longitude': longitude,
      'speed_kmh': speedKmh,
      'heading': heading,
      'recorded_at': recordedAt.toUtc().toIso8601String(),
      if (includeBookingId && bookingId != null && bookingId!.isNotEmpty)
        'booking_id': bookingId,
      if (batteryLevel != null) 'battery_level': batteryLevel,
      if (isCharging != null) 'is_charging': isCharging,
      if (isMockLocation != null) 'is_mock_location': isMockLocation,
    };
  }

  factory SopTelemetryPoint.fromJson(SopJsonMap json) {
    double d(dynamic v) => (v is num) ? v.toDouble() : (double.tryParse('$v') ?? 0);
    return SopTelemetryPoint(
      latitude: d(json['latitude']),
      longitude: d(json['longitude']),
      speedKmh: d(json['speed_kmh']),
      heading: d(json['heading']),
      recordedAt: _sopDate(json['recorded_at']) ?? DateTime.now().toUtc(),
      bookingId: _sopOptStr(json['booking_id']),
      batteryLevel: _sopOptInt(json['battery_level']),
      isCharging:
          json['is_charging'] is bool ? json['is_charging'] as bool : null,
      isMockLocation: json['is_mock_location'] is bool
          ? json['is_mock_location'] as bool
          : null,
    );
  }
}

class DriverAssignmentModel {
  const DriverAssignmentModel({
    required this.id,
    required this.assignmentCode,
    required this.driverId,
    required this.driverName,
    required this.driverUserId,
    required this.requesterName,
    required this.assignmentType,
    required this.vehicleNote,
    required this.destination,
    required this.status,
    this.driverAckStatus = 'PENDING',
    this.driverAckAt,
    this.driverAppealCategory,
    this.driverAppealReason,
    this.requesterDepartment,
    this.requesterPhone,
    this.assignedByName,
    this.tripPurpose,
    this.startTime,
    this.endTime,
    this.notes,
    this.gatePassQr,
    this.qrImageDataUrl,
    this.gateCheckoutAt,
    this.gateCheckoutByName,
    this.gateReturnedAt,
  });

  final String id;
  final String assignmentCode;
  final String driverId;
  final String driverName;
  final String driverUserId;
  final String requesterName;
  final String? requesterDepartment;
  final String? requesterPhone;
  final String? assignedByName;
  final String? tripPurpose;
  final String assignmentType;
  final String vehicleNote;
  final String destination;
  final DateTime? startTime;
  final DateTime? endTime;
  final String status;
  final String driverAckStatus;
  final DateTime? driverAckAt;
  final String? driverAppealCategory;
  final String? driverAppealReason;
  final String? notes;
  final String? gatePassQr;
  final String? qrImageDataUrl;
  final DateTime? gateCheckoutAt;
  final String? gateCheckoutByName;
  final DateTime? gateReturnedAt;

  Uint8List? get qrImageBytes {
    final raw = qrImageDataUrl;
    if (raw == null || raw.isEmpty) return null;
    final idx = raw.indexOf(',');
    final b64 = idx >= 0 ? raw.substring(idx + 1) : raw;
    try {
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  bool get isScheduled => status == 'SCHEDULED';
  bool get isInProgress => status == 'IN_PROGRESS';
  bool get isActive => isScheduled || isInProgress;
  bool get needsDriverAck => isActive && driverAckStatus == 'PENDING';
  bool get isDriverConfirmed => driverAckStatus == 'CONFIRMED';
  bool get isDriverAppealed => driverAckStatus == 'APPEALED';
  bool get isScheduledDayReached {
    if (startTime == null) return true;
    final now = DateTime.now();
    final st = startTime!.toLocal();
    final todayNum = now.year * 10000 + now.month * 100 + now.day;
    final startNum = st.year * 10000 + st.month * 100 + st.day;
    return todayNum >= startNum;
  }

  bool get isScheduledLocked =>
      isScheduled && isDriverConfirmed && !isScheduledDayReached;

  bool get isReadyToStartTask =>
      isScheduled && isDriverConfirmed && isScheduledDayReached;

  bool get canAppeal => isScheduled && driverAckStatus != 'APPEAL_APPROVED';

  factory DriverAssignmentModel.fromJson(SopJsonMap json) {
    return DriverAssignmentModel(
      id: _sopStr(json['id']),
      assignmentCode: _sopStr(json['assignment_code']),
      driverId: _sopStr(json['driver_id']),
      driverName: _sopStr(json['driver_name'], '-'),
      driverUserId: _sopStr(json['driver_user_id']),
      requesterName: _sopStr(json['requester_name'], '-'),
      requesterDepartment: _sopOptStr(json['requester_department']),
      requesterPhone: _sopOptStr(json['requester_phone']),
      assignedByName: _sopOptStr(json['assigned_by_name']),
      tripPurpose: _sopOptStr(json['trip_purpose']),
      assignmentType: _sopStr(json['assignment_type'], 'DRIVER_ONLY'),
      vehicleNote: _sopStr(json['vehicle_note'], 'Kendaraan Pribadi / Non-Pool'),
      destination: _sopStr(json['destination'], '-'),
      startTime: _sopDate(json['start_time']),
      endTime: _sopDate(json['end_time']),
      status: _sopStr(json['status'], 'SCHEDULED').toUpperCase(),
      driverAckStatus: _sopStr(json['driver_ack_status'], 'PENDING').toUpperCase(),
      driverAckAt: _sopDate(json['driver_ack_at']),
      driverAppealCategory: _sopOptStr(json['driver_appeal_category']),
      driverAppealReason: _sopOptStr(json['driver_appeal_reason']),
      notes: _sopOptStr(json['notes']),
      gatePassQr: _sopOptStr(json['gate_pass_qr']),
      qrImageDataUrl: _sopOptStr(json['qr_image_data_url']),
      gateCheckoutAt: _sopDate(json['gate_checkout_at']),
      gateCheckoutByName: _sopOptStr(json['gate_checkout_by_name']),
      gateReturnedAt: _sopDate(json['gate_returned_at']),
    );
  }
}

class DriverNotificationModel {
  const DriverNotificationModel({
    required this.id,
    required this.notifType,
    required this.title,
    required this.body,
    required this.requiresAck,
    required this.isRead,
    this.taskKind,
    this.taskId,
    this.readAt,
    this.createdAt,
  });

  final String id;
  final String notifType;
  final String? taskKind;
  final String? taskId;
  final String title;
  final String body;
  final bool requiresAck;
  final bool isRead;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get isEmergency => notifType == 'EMERGENCY_ASSIGNMENT';

  factory DriverNotificationModel.fromJson(SopJsonMap json) {
    return DriverNotificationModel(
      id: _sopStr(json['id']),
      notifType: _sopStr(json['notif_type']),
      taskKind: _sopOptStr(json['task_kind']),
      taskId: _sopOptStr(json['task_id']),
      title: _sopStr(json['title']),
      body: _sopStr(json['body']),
      requiresAck: json['requires_ack'] == true,
      isRead: json['is_read'] == true,
      readAt: _sopDate(json['read_at']),
      createdAt: _sopDate(json['created_at']),
    );
  }
}

class DriverNotificationFeed {
  const DriverNotificationFeed({
    required this.unreadCount,
    required this.pendingAckCount,
    required this.items,
  });

  final int unreadCount;
  final int pendingAckCount;
  final List<DriverNotificationModel> items;

  factory DriverNotificationFeed.fromJson(SopJsonMap json) {
    return DriverNotificationFeed(
      unreadCount: _sopInt(json['unread_count']),
      pendingAckCount: _sopInt(json['pending_ack_count']),
      items: _sopMapList(json['items'])
          .map(DriverNotificationModel.fromJson)
          .toList(),
    );
  }
}

class DriverHrisScheduleModel {
  const DriverHrisScheduleModel({
    required this.id,
    required this.scheduleType,
    required this.source,
    this.startTime,
    this.endTime,
    this.notes,
  });

  final String id;
  final String scheduleType;
  final DateTime? startTime;
  final DateTime? endTime;
  final String? notes;
  final String source;

  factory DriverHrisScheduleModel.fromJson(SopJsonMap json) {
    return DriverHrisScheduleModel(
      id: _sopStr(json['id']),
      scheduleType: _sopStr(json['schedule_type'], 'SHIFT').toUpperCase(),
      startTime: _sopDate(json['start_time']),
      endTime: _sopDate(json['end_time']),
      notes: _sopOptStr(json['notes']),
      source: _sopStr(json['source'], 'HRIS'),
    );
  }
}

class DriverUnifiedScheduleModel {
  const DriverUnifiedScheduleModel({
    required this.poolBookings,
    required this.driverAssignments,
    required this.hrisSchedules,
    this.from,
    this.to,
  });

  final DateTime? from;
  final DateTime? to;
  final List<SopWorkflowModel> poolBookings;
  final List<DriverAssignmentModel> driverAssignments;
  final List<DriverHrisScheduleModel> hrisSchedules;

  factory DriverUnifiedScheduleModel.fromJson(SopJsonMap json) {
    return DriverUnifiedScheduleModel(
      from: _sopDate(json['from']),
      to: _sopDate(json['to']),
      poolBookings: _sopMapList(json['pool_bookings'])
          .map(SopWorkflowModel.fromJson)
          .toList(),
      driverAssignments: _sopMapList(json['driver_assignments'])
          .map(DriverAssignmentModel.fromJson)
          .toList(),
      hrisSchedules: _sopMapList(json['hris_schedules'])
          .map(DriverHrisScheduleModel.fromJson)
          .toList(),
    );
  }
}

class DriverExpenseReportModel {
  const DriverExpenseReportModel({
    required this.id,
    required this.taskKind,
    required this.taskCode,
    required this.taskLabel,
    required this.expenseCategory,
    required this.amount,
    required this.receiptImageUrl,
    required this.billedTo,
    required this.status,
    this.bookingId,
    this.driverAssignmentId,
    this.liters,
    this.fuelTypeCode,
    this.unitPricePerLiter,
    this.isFullTank = false,
    this.merchantName,
    this.description,
    this.expenseDate,
    this.createdAt,
  });

  final String id;
  final String taskKind;
  final String? bookingId;
  final String? driverAssignmentId;
  final String taskCode;
  final String taskLabel;
  final String expenseCategory;
  final double amount;
  final double? liters;
  final String? fuelTypeCode;
  final double? unitPricePerLiter;
  final bool isFullTank;
  final String? merchantName;
  final String? description;
  final String receiptImageUrl;
  final String billedTo;
  final String status;
  final DateTime? expenseDate;
  final DateTime? createdAt;

  bool get canEdit => status == 'SUBMITTED';

  factory DriverExpenseReportModel.fromJson(SopJsonMap json) {
    return DriverExpenseReportModel(
      id: _sopStr(json['id']),
      taskKind: _sopStr(json['task_kind'], 'POOL_BOOKING'),
      bookingId: _sopOptStr(json['booking_id']),
      driverAssignmentId: _sopOptStr(json['driver_assignment_id']),
      taskCode: _sopStr(json['task_code'], '-'),
      taskLabel: _sopStr(json['task_label'], '-'),
      expenseCategory: _sopStr(json['expense_category'], 'OTHER').toUpperCase(),
      amount: _sopOptDouble(json['amount']) ?? 0,
      liters: _sopOptDouble(json['liters']),
      fuelTypeCode: _sopOptStr(json['fuel_type_code']),
      unitPricePerLiter: _sopOptDouble(json['unit_price_per_liter']),
      isFullTank: json['is_full_tank'] == true,
      merchantName: _sopOptStr(json['merchant_name']),
      description: _sopOptStr(json['description']),
      receiptImageUrl: _sopStr(json['receipt_image_url']),
      billedTo: _sopStr(json['billed_to'], 'COMPANY').toUpperCase(),
      status: _sopStr(json['status'], 'SUBMITTED').toUpperCase(),
      expenseDate: _sopDate(json['expense_date']),
      createdAt: _sopDate(json['created_at']),
    );
  }
}

class DriverExpenseListResponse {
  const DriverExpenseListResponse({
    required this.totalAmount,
    required this.totalCount,
    required this.submittedCount,
    required this.verifiedCount,
    required this.items,
  });

  final double totalAmount;
  final int totalCount;
  final int submittedCount;
  final int verifiedCount;
  final List<DriverExpenseReportModel> items;

  factory DriverExpenseListResponse.fromJson(SopJsonMap json) {
    return DriverExpenseListResponse(
      totalAmount: _sopOptDouble(json['total_amount']) ?? 0,
      totalCount: _sopInt(json['total_count']),
      submittedCount: _sopInt(json['submitted_count']),
      verifiedCount: _sopInt(json['verified_count']),
      items: _sopMapList(json['items'])
          .map(DriverExpenseReportModel.fromJson)
          .toList(),
    );
  }
}

class DriverJobHistoryItem {
  const DriverJobHistoryItem({
    required this.taskKind,
    required this.taskId,
    required this.taskCode,
    required this.status,
    required this.driverName,
    required this.requesterName,
    required this.vehicleLabel,
    required this.destination,
    this.plateNumber,
    this.startTime,
    this.endTime,
    this.actualStartAt,
    this.actualEndAt,
    this.startOdometerKm,
    this.endOdometerKm,
    this.distanceKm,
    this.durationMinutes,
    this.completedAt,
  });

  final String taskKind; // POOL_BOOKING | DRIVER_ASSIGNMENT
  final String taskId;
  final String taskCode;
  final String status;
  final String driverName;
  final String requesterName;
  final String vehicleLabel;
  final String? plateNumber;
  final String destination;
  final DateTime? startTime;
  final DateTime? endTime;
  final DateTime? actualStartAt;
  final DateTime? actualEndAt;
  final int? startOdometerKm;
  final int? endOdometerKm;
  final int? distanceKm;
  final int? durationMinutes;
  final DateTime? completedAt;

  bool get isCompleted => status == 'COMPLETED' || status == 'CHECKED_IN';
  bool get isPool => taskKind == 'POOL_BOOKING';

  factory DriverJobHistoryItem.fromJson(SopJsonMap json) {
    return DriverJobHistoryItem(
      taskKind: _sopStr(json['task_kind'], 'POOL_BOOKING'),
      taskId: _sopStr(json['task_id']),
      taskCode: _sopStr(json['task_code'], '-'),
      status: _sopStr(json['status'], 'COMPLETED').toUpperCase(),
      driverName: _sopStr(json['driver_name'], '-'),
      requesterName: _sopStr(json['requester_name'], '-'),
      vehicleLabel: _sopStr(json['vehicle_label'], '-'),
      plateNumber: _sopOptStr(json['plate_number']),
      destination: _sopStr(json['destination'], '-'),
      startTime: _sopDate(json['start_time']),
      endTime: _sopDate(json['end_time']),
      actualStartAt: _sopDate(json['actual_start_at']),
      actualEndAt: _sopDate(json['actual_end_at']),
      startOdometerKm: _sopOptInt(json['start_odometer_km']),
      endOdometerKm: _sopOptInt(json['end_odometer_km']),
      distanceKm: _sopOptInt(json['distance_km']),
      durationMinutes: _sopOptInt(json['duration_minutes']),
      completedAt: _sopDate(json['completed_at']),
    );
  }
}

class DriverJobHistorySummary {
  const DriverJobHistorySummary({
    this.totalCompleted = 0,
    this.totalCancelled = 0,
    this.poolTrips = 0,
    this.nonPoolTrips = 0,
    this.totalDistanceKm = 0,
    this.totalDurationMinutes = 0,
  });

  final int totalCompleted;
  final int totalCancelled;
  final int poolTrips;
  final int nonPoolTrips;
  final int totalDistanceKm;
  final int totalDurationMinutes;

  factory DriverJobHistorySummary.fromJson(SopJsonMap json) {
    return DriverJobHistorySummary(
      totalCompleted: _sopInt(json['total_completed']),
      totalCancelled: _sopInt(json['total_cancelled']),
      poolTrips: _sopInt(json['pool_trips']),
      nonPoolTrips: _sopInt(json['non_pool_trips']),
      totalDistanceKm: _sopInt(json['total_distance_km']),
      totalDurationMinutes: _sopInt(json['total_duration_minutes']),
    );
  }
}

class DriverJobHistoryResponse {
  const DriverJobHistoryResponse({
    required this.summary,
    required this.items,
  });

  final DriverJobHistorySummary summary;
  final List<DriverJobHistoryItem> items;

  factory DriverJobHistoryResponse.fromJson(SopJsonMap json) {
    return DriverJobHistoryResponse(
      summary: DriverJobHistorySummary.fromJson(_sopMap(json['summary'])),
      items: _sopMapList(json['items'])
          .map(DriverJobHistoryItem.fromJson)
          .toList(),
    );
  }
}

// ---------------------------------------------------------------------------
// Wave 3 — MEL Closed-Loop, Open Defects, Repair Verification & 2D Damage Pins
// ---------------------------------------------------------------------------

class DamagePinModel {
  const DamagePinModel({
    required this.id,
    required this.view,
    required this.x,
    required this.y,
    required this.note,
    this.photoUrl,
    this.isExisting = false,
    this.createdAt,
  });

  final String id;

  /// TOP | FRONT | BACK | LEFT | RIGHT
  final String view;
  final double x;
  final double y;
  final String note;
  final String? photoUrl;
  final bool isExisting;
  final String? createdAt;

  SopJsonMap toJson() {
    return <String, dynamic>{
      'id': id,
      'view': view,
      'x': x,
      'y': y,
      'note': note,
      if (photoUrl != null && photoUrl!.isNotEmpty) 'photo_url': photoUrl,
      'is_existing': isExisting,
      if (createdAt != null && createdAt!.isNotEmpty) 'created_at': createdAt,
    };
  }

  factory DamagePinModel.fromJson(SopJsonMap json) {
    double clamp01(dynamic v) {
      final d = _sopOptDouble(v) ?? 0.5;
      return d.clamp(0.0, 1.0).toDouble();
    }

    return DamagePinModel(
      id: _sopStr(json['id']),
      view: _sopStr(json['view'], 'TOP').toUpperCase(),
      x: clamp01(json['x']),
      y: clamp01(json['y']),
      note: _sopStr(json['note']),
      photoUrl: _sopOptStr(json['photo_url']),
      isExisting: json['is_existing'] == true,
      createdAt: _sopOptStr(json['created_at']),
    );
  }
}

class PreflightOpenDefectModel {
  const PreflightOpenDefectModel({
    required this.id,
    required this.issueNumber,
    required this.category,
    required this.title,
    this.description = '',
    required this.priority,
    required this.status,
    this.isUnsafeToDrive = false,
    this.photoUrls = const [],
    this.createdAt,
  });

  final String id;
  final String issueNumber;
  final String category;
  final String title;
  final String description;
  final String priority;
  final String status;
  final bool isUnsafeToDrive;
  final List<String> photoUrls;
  final DateTime? createdAt;

  factory PreflightOpenDefectModel.fromJson(SopJsonMap json) {
    final rawPhotos = json['photo_urls'];
    final photos = rawPhotos is List
        ? rawPhotos.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    return PreflightOpenDefectModel(
      id: _sopStr(json['id']),
      issueNumber: _sopStr(json['issue_number'], '-'),
      category: _sopStr(json['category'], 'OTHER').toUpperCase(),
      title: _sopStr(json['title'], '-'),
      description: _sopStr(json['description']),
      priority: _sopStr(json['priority'], 'MEDIUM').toUpperCase(),
      status: _sopStr(json['status'], 'OPEN').toUpperCase(),
      isUnsafeToDrive: json['is_unsafe_to_drive'] == true,
      photoUrls: photos,
      createdAt: _sopDate(json['created_at']),
    );
  }
}

class PendingRepairVerificationModel {
  const PendingRepairVerificationModel({
    required this.id,
    required this.issueNumber,
    required this.title,
    required this.category,
    required this.status,
    this.resolutionNotes = '',
    this.resolvedAt,
  });

  final String id;
  final String issueNumber;
  final String title;
  final String category;
  final String status;
  final String resolutionNotes;
  final DateTime? resolvedAt;

  factory PendingRepairVerificationModel.fromJson(SopJsonMap json) {
    return PendingRepairVerificationModel(
      id: _sopStr(json['id']),
      issueNumber: _sopStr(json['issue_number'], '-'),
      title: _sopStr(json['title'], '-'),
      category: _sopStr(json['category'], 'OTHER').toUpperCase(),
      status: _sopStr(json['status'], 'RESOLVED').toUpperCase(),
      resolutionNotes: _sopStr(json['resolution_notes']),
      resolvedAt: _sopDate(json['resolved_at']),
    );
  }
}

class PreflightContextModel {
  const PreflightContextModel({
    this.taskKind = '',
    this.taskId,
    this.vehicleId,
    this.plateNumber = '',
    this.openDefects = const [],
    this.existingDamagePins = const [],
    this.pendingRepairVerifications = const [],
  });

  static const PreflightContextModel empty = PreflightContextModel();

  final String taskKind;
  final String? taskId;
  final String? vehicleId;
  final String plateNumber;
  final List<PreflightOpenDefectModel> openDefects;
  final List<DamagePinModel> existingDamagePins;
  final List<PendingRepairVerificationModel> pendingRepairVerifications;

  factory PreflightContextModel.fromJson(SopJsonMap json) {
    return PreflightContextModel(
      taskKind: _sopStr(json['task_kind']),
      taskId: _sopOptStr(json['task_id']),
      vehicleId: _sopOptStr(json['vehicle_id']),
      plateNumber: _sopStr(json['plate_number']),
      openDefects: _sopMapList(json['open_defects'])
          .map(PreflightOpenDefectModel.fromJson)
          .toList(),
      existingDamagePins: _sopMapList(json['existing_damage_pins'])
          .map(DamagePinModel.fromJson)
          .toList(),
      pendingRepairVerifications:
          _sopMapList(json['pending_repair_verifications'])
              .map(PendingRepairVerificationModel.fromJson)
              .toList(),
    );
  }
}

class TrackingConfigModel {
  const TrackingConfigModel({
    this.trackingActive = true,
    this.watchdogMode = 'SHADOW_LOG_ONLY',
    this.pingMovingSec = 30,
    this.pingIdleSec = 180,
    this.vehicleOverride = 'DEFAULT',
    this.driverMode = 'INTERNAL_DRIVER',
    this.reasonLabel = '',
  });

  final bool trackingActive;
  final String watchdogMode; // OFF | SHADOW_LOG_ONLY | STRICT_ALERT
  final int pingMovingSec;
  final int pingIdleSec;
  final String vehicleOverride;
  final String driverMode;
  final String reasonLabel;

  factory TrackingConfigModel.fromJson(SopJsonMap json) {
    final moving = _sopOptInt(json['ping_moving_sec']) ?? 30;
    final idle = _sopOptInt(json['ping_idle_sec']) ?? 180;
    return TrackingConfigModel(
      trackingActive: json['tracking_active'] != false,
      watchdogMode: _sopStr(json['watchdog_mode'], 'SHADOW_LOG_ONLY').toUpperCase(),
      pingMovingSec: moving < 5 ? 30 : moving,
      pingIdleSec: idle < 15 ? 180 : idle,
      vehicleOverride: _sopStr(json['vehicle_override'], 'DEFAULT').toUpperCase(),
      driverMode: _sopStr(json['driver_mode'], 'INTERNAL_DRIVER').toUpperCase(),
      reasonLabel: _sopStr(json['reason_label']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'tracking_active': trackingActive,
        'watchdog_mode': watchdogMode,
        'ping_moving_sec': pingMovingSec,
        'ping_idle_sec': pingIdleSec,
        'vehicle_override': vehicleOverride,
        'driver_mode': driverMode,
        'reason_label': reasonLabel,
      };
}

class FuelTypeRefModel {
  const FuelTypeRefModel({
    required this.code,
    required this.label,
    this.pricePerLiter = 0,
  });

  final String code;
  final String label;
  final double pricePerLiter;

  factory FuelTypeRefModel.fromJson(SopJsonMap json) {
    final meta = json['metadata'];
    double price = 0;
    if (meta is Map) {
      price = _sopOptDouble(meta['price_per_liter']) ?? 0;
    } else {
      price = _sopOptDouble(json['price_per_liter']) ?? 0;
    }
    return FuelTypeRefModel(
      code: _sopStr(json['code']).toUpperCase(),
      label: _sopStr(json['label']),
      pricePerLiter: price,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'code': code,
        'label': label,
        'price_per_liter': pricePerLiter,
      };
}
