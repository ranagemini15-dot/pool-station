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
    required this.plateNumber,
    required this.vehicleName,
    required this.vehicleQrCode,
    required this.vehicleCategory,
    required this.lastOdometerKm,
    required this.keyCustodyLocation,
    required this.gpsOfflineIncidentsCount,
    required this.checklistItems,
    this.startTime,
    this.endTime,
    this.gatePassQr,
    this.qrImageDataUrl,
    this.preCheckoutCompletedAt,
    this.preCheckoutOdometerKm,
    this.preCheckoutFuelPct,
    this.gateCheckoutAt,
    this.gateReturnedAt,
    this.postCheckinCompletedAt,
    this.postCheckinOdometerKm,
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
  final String plateNumber;
  final String vehicleName;
  final String vehicleQrCode;
  final String vehicleCategory;
  final int lastOdometerKm;
  final String keyCustodyLocation;
  final String? gatePassQr;
  final String? qrImageDataUrl;
  final DateTime? preCheckoutCompletedAt;
  final int? preCheckoutOdometerKm;
  final int? preCheckoutFuelPct;
  final DateTime? gateCheckoutAt;
  final DateTime? gateReturnedAt;
  final DateTime? postCheckinCompletedAt;
  final int? postCheckinOdometerKm;
  final DateTime? keysReturnedAt;
  final DateTime? lastTelemetryAt;
  final int gpsOfflineIncidentsCount;
  final List<SopChecklistItemModel> checklistItems;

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
      plateNumber: _sopStr(json['plate_number'], '-'),
      vehicleName: _sopStr(json['vehicle_name'], '-'),
      vehicleQrCode: _sopStr(json['vehicle_qr_code']),
      vehicleCategory: _sopStr(json['vehicle_category'], 'MPV'),
      lastOdometerKm: _sopInt(json['last_odometer_km']),
      keyCustodyLocation: _sopStr(json['key_custody_location'], 'SECURITY_POST'),
      gatePassQr: _sopOptStr(json['gate_pass_qr']),
      qrImageDataUrl: _sopOptStr(json['qr_image_data_url']),
      preCheckoutCompletedAt: _sopDate(json['pre_checkout_completed_at']),
      preCheckoutOdometerKm: _sopOptInt(json['pre_checkout_odometer_km']),
      preCheckoutFuelPct: _sopOptInt(json['pre_checkout_fuel_pct']),
      gateCheckoutAt: _sopDate(json['gate_checkout_at']),
      gateReturnedAt: _sopDate(json['gate_returned_at']),
      postCheckinCompletedAt: _sopDate(json['post_checkin_completed_at']),
      postCheckinOdometerKm: _sopOptInt(json['post_checkin_odometer_km']),
      keysReturnedAt: _sopDate(json['keys_returned_at']),
      lastTelemetryAt: _sopDate(json['last_telemetry_at']),
      gpsOfflineIncidentsCount: _sopInt(json['gps_offline_incidents_count']),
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
  });

  final double latitude;
  final double longitude;
  final double speedKmh;
  final double heading;
  final DateTime recordedAt;

  SopJsonMap toJson() {
    return <String, dynamic>{
      'latitude': latitude,
      'longitude': longitude,
      'speed_kmh': speedKmh,
      'heading': heading,
      'recorded_at': recordedAt.toUtc().toIso8601String(),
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
    );
  }
}
