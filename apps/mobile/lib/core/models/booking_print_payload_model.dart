import 'dart:convert';
import 'dart:typed_data';

typedef PrintJsonMap = Map<String, dynamic>;

PrintJsonMap _asMap(dynamic value) {
  if (value is PrintJsonMap) return value;
  return const <String, dynamic>{};
}

List<PrintJsonMap> _asMapList(dynamic value) {
  final out = <PrintJsonMap>[];
  if (value is List<dynamic>) {
    for (final item in value) {
      if (item is PrintJsonMap) out.add(item);
    }
  }
  return out;
}

int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse((value ?? '').toString()) ?? 0;
}

DateTime? _asDate(dynamic value) {
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value.trim());
  }
  return null;
}

String _asStr(dynamic value, [String fallback = '']) {
  final s = (value ?? '').toString().trim();
  return s.isEmpty ? fallback : s;
}

String? _asOptStr(dynamic value) {
  if (value == null) return null;
  final s = value.toString().trim();
  return s.isEmpty ? null : s;
}

class PrintTenantInfo {
  const PrintTenantInfo({
    required this.name,
    required this.poolName,
    required this.emergencyPhone,
  });

  final String name;
  final String poolName;
  final String emergencyPhone;

  factory PrintTenantInfo.fromJson(PrintJsonMap json) {
    return PrintTenantInfo(
      name: _asStr(json['name'], 'Pool Station'),
      poolName: _asStr(json['pool_name'], 'Pool Utama'),
      emergencyPhone: _asStr(json['emergency_phone'], '-'),
    );
  }
}

class PrintBookingInfo {
  const PrintBookingInfo({
    required this.id,
    required this.bookingCode,
    required this.status,
    required this.tripPurpose,
    required this.destination,
    required this.costCenterCode,
    required this.startTime,
    required this.endTime,
    required this.passengerCount,
    required this.requesterName,
    required this.requesterDepartment,
    required this.overrideReason,
  });

  final String id;
  final String bookingCode;
  final String status;
  final String tripPurpose;
  final String destination;
  final String costCenterCode;
  final DateTime? startTime;
  final DateTime? endTime;
  final int passengerCount;
  final String requesterName;
  final String requesterDepartment;
  final String overrideReason;

  factory PrintBookingInfo.fromJson(PrintJsonMap json) {
    return PrintBookingInfo(
      id: _asStr(json['id']),
      bookingCode: _asStr(json['booking_code']),
      status: _asStr(json['status']),
      tripPurpose: _asStr(json['trip_purpose'], 'OPERASIONAL'),
      destination: _asStr(json['destination'], '-'),
      costCenterCode: _asStr(json['cost_center_code']),
      startTime: _asDate(json['start_time']),
      endTime: _asDate(json['end_time']),
      passengerCount: _asInt(json['passenger_count']),
      requesterName: _asStr(json['requester_name'], '-'),
      requesterDepartment: _asStr(json['requester_department'], '-'),
      overrideReason: _asStr(json['override_reason']),
    );
  }
}

class PrintVehicleInfo {
  const PrintVehicleInfo({
    required this.plateNumber,
    required this.brandModel,
    required this.ownershipType,
    required this.lastOdometerKm,
    this.fleetCardNo,
    this.vendorEmergencyPhone,
  });

  final String plateNumber;
  final String brandModel;
  final String ownershipType;
  final int lastOdometerKm;
  final String? fleetCardNo;
  final String? vendorEmergencyPhone;

  factory PrintVehicleInfo.fromJson(PrintJsonMap json) {
    return PrintVehicleInfo(
      plateNumber: _asStr(json['plate_number'], '-'),
      brandModel: _asStr(json['brand_model'], '-'),
      ownershipType: _asStr(json['ownership_type'], 'OWNED'),
      lastOdometerKm: _asInt(json['last_odometer_km']),
      fleetCardNo: _asOptStr(json['fleet_card_no']),
      vendorEmergencyPhone: _asOptStr(json['vendor_emergency_phone']),
    );
  }
}

class PrintDriverInfo {
  const PrintDriverInfo({
    required this.driverMode,
    required this.fullName,
    required this.phone,
    required this.simNumberMasked,
    this.ktpNumberMasked,
    this.relation,
  });

  final String driverMode;
  final String fullName;
  final String phone;
  final String simNumberMasked;
  final String? ktpNumberMasked;
  final String? relation;

  factory PrintDriverInfo.fromJson(PrintJsonMap json) {
    return PrintDriverInfo(
      driverMode: _asStr(json['driver_mode'], 'SELF'),
      fullName: _asStr(json['full_name'], '-'),
      phone: _asStr(json['phone'], '-'),
      simNumberMasked: _asStr(json['sim_number_masked'], '-'),
      ktpNumberMasked: _asOptStr(json['ktp_number_masked']),
      relation: _asOptStr(json['relation']),
    );
  }
}

class PrintApprovalStep {
  const PrintApprovalStep({
    required this.stepLabel,
    required this.approverName,
    required this.decision,
    required this.isOverride,
    this.decidedAt,
  });

  final String stepLabel;
  final String approverName;
  final String decision;
  final bool isOverride;
  final DateTime? decidedAt;

  factory PrintApprovalStep.fromJson(PrintJsonMap json) {
    return PrintApprovalStep(
      stepLabel: _asStr(json['step_label']),
      approverName: _asStr(json['approver_name'], '-'),
      decision: _asStr(json['decision']),
      isOverride: json['is_override'] == true,
      decidedAt: _asDate(json['decided_at']),
    );
  }
}

class BookingPrintPayloadModel {
  const BookingPrintPayloadModel({
    required this.documentType,
    required this.documentNumber,
    required this.printedAt,
    required this.printedByName,
    required this.qrVerifyToken,
    required this.qrImageDataUrl,
    required this.tenant,
    required this.booking,
    required this.vehicle,
    required this.driver,
    required this.approvals,
  });

  final String documentType;
  final String documentNumber;
  final DateTime? printedAt;
  final String printedByName;
  final String qrVerifyToken;
  final String qrImageDataUrl;
  final PrintTenantInfo tenant;
  final PrintBookingInfo booking;
  final PrintVehicleInfo vehicle;
  final PrintDriverInfo driver;
  final List<PrintApprovalStep> approvals;

  bool get allowWaiver =>
      booking.tripPurpose.toUpperCase() == 'PRIBADI' ||
      driver.driverMode.toUpperCase() == 'EXTERNAL_DRIVER';

  Uint8List? get qrImageBytes {
    final raw = qrImageDataUrl.trim();
    if (raw.isEmpty) return null;
    final commaIdx = raw.indexOf(',');
    final b64 = commaIdx >= 0 ? raw.substring(commaIdx + 1) : raw;
    try {
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  factory BookingPrintPayloadModel.fromJson(PrintJsonMap json) {
    return BookingPrintPayloadModel(
      documentType: _asStr(json['document_type'], 'SURAT_JALAN'),
      documentNumber: _asStr(json['document_number']),
      printedAt: _asDate(json['printed_at']),
      printedByName: _asStr(json['printed_by_name'], '-'),
      qrVerifyToken: _asStr(json['qr_verify_token']),
      qrImageDataUrl: _asStr(json['qr_image_data_url']),
      tenant: PrintTenantInfo.fromJson(_asMap(json['tenant'])),
      booking: PrintBookingInfo.fromJson(_asMap(json['booking'])),
      vehicle: PrintVehicleInfo.fromJson(_asMap(json['vehicle'])),
      driver: PrintDriverInfo.fromJson(_asMap(json['driver'])),
      approvals: _asMapList(json['approvals'])
          .map(PrintApprovalStep.fromJson)
          .toList(),
    );
  }
}
