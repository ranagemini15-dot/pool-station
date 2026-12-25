import 'package:intl/intl.dart';

class PoolModel {
  const PoolModel({
    required this.id,
    required this.code,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
  });

  final String id;
  final String code;
  final String name;
  final double latitude;
  final double longitude;
  final int radiusMeters;

  factory PoolModel.fromJson(Map<String, dynamic> json) => PoolModel(
        id: json['id'] as String,
        code: (json['code'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
        radiusMeters: (json['radius_meters'] as num?)?.toInt() ?? 150,
      );
}

class VehicleModel {
  const VehicleModel({
    required this.id,
    required this.plateNumber,
    required this.qrCode,
    required this.brand,
    required this.model,
    required this.category,
    required this.ownershipType,
    required this.status,
    required this.seatCapacity,
    required this.currentOdometerKm,
    required this.allowPersonalTrip,
    required this.allowExternalDriver,
    required this.isActive,
    this.currentPoolId,
  });

  final String id;
  final String plateNumber;
  final String qrCode;
  final String brand;
  final String model;
  final String category;
  final String ownershipType;
  final String status;
  final int seatCapacity;
  final int currentOdometerKm;
  final bool allowPersonalTrip;
  final bool allowExternalDriver;
  final bool isActive;
  final String? currentPoolId;

  bool get isBookable =>
      isActive && status != 'MAINTENANCE' && status != 'OUT_OF_SERVICE';

  factory VehicleModel.fromJson(Map<String, dynamic> json) => VehicleModel(
        id: json['id'] as String,
        plateNumber: (json['plate_number'] as String?) ?? '',
        qrCode: (json['qr_code'] as String?) ?? '',
        brand: (json['brand'] as String?) ?? '',
        model: (json['model'] as String?) ?? '',
        category: (json['category'] as String?) ?? 'MPV',
        ownershipType: (json['ownership_type'] as String?) ?? 'OWNED',
        status: (json['status'] as String?) ?? 'AVAILABLE',
        seatCapacity: (json['seat_capacity'] as num?)?.toInt() ?? 5,
        currentOdometerKm: (json['current_odometer_km'] as num?)?.toInt() ?? 0,
        allowPersonalTrip: (json['allow_personal_trip'] as bool?) ?? true,
        allowExternalDriver: (json['allow_external_driver'] as bool?) ?? true,
        isActive: (json['is_active'] as bool?) ?? true,
        currentPoolId: json['current_pool_id'] as String?,
      );
}

class BookingModel {
  const BookingModel({
    required this.id,
    required this.bookingCode,
    required this.vehicleId,
    required this.tripPurpose,
    required this.driverMode,
    required this.destination,
    required this.passengerCount,
    required this.startTime,
    required this.endTime,
    required this.status,
    this.gatePassQr,
    this.notes,
    this.externalDriverName,
    this.externalDriverRelation,
  });

  final String id;
  final String bookingCode;
  final String vehicleId;
  final String tripPurpose;
  final String driverMode;
  final String destination;
  final int passengerCount;
  final String startTime;
  final String endTime;
  final String status;
  final String? gatePassQr;
  final String? notes;
  final String? externalDriverName;
  final String? externalDriverRelation;

  factory BookingModel.fromJson(Map<String, dynamic> json) => BookingModel(
        id: json['id'] as String,
        bookingCode: (json['booking_code'] as String?) ?? '',
        vehicleId: (json['vehicle_id'] as String?) ?? '',
        tripPurpose: (json['trip_purpose'] as String?) ?? 'OPERASIONAL',
        driverMode: (json['driver_mode'] as String?) ?? 'SELF',
        destination: (json['destination'] as String?) ?? '',
        passengerCount: (json['passenger_count'] as num?)?.toInt() ?? 1,
        startTime: (json['start_time'] as String?) ?? '',
        endTime: (json['end_time'] as String?) ?? '',
        status: (json['status'] as String?) ?? 'PENDING_APPROVAL',
        gatePassQr: json['gate_pass_qr'] as String?,
        notes: json['notes'] as String?,
        externalDriverName: json['external_driver_name'] as String?,
        externalDriverRelation: json['external_driver_relation'] as String?,
      );
}

class AvailableDriverModel {
  const AvailableDriverModel({
    required this.driverId,
    required this.employeeId,
    required this.fullName,
    this.simType,
  });

  final String driverId;
  final String employeeId;
  final String fullName;
  final String? simType;

  factory AvailableDriverModel.fromJson(Map<String, dynamic> json) =>
      AvailableDriverModel(
        driverId: json['driver_id'] as String,
        employeeId: (json['employee_id'] as String?) ?? '',
        fullName: (json['full_name'] as String?) ?? '',
        simType: json['sim_type'] as String?,
      );
}

class InspectionTemplateModel {
  const InspectionTemplateModel({
    required this.id,
    required this.vehicleCategory,
    required this.itemCode,
    required this.itemLabel,
    required this.isRequired,
    required this.sortOrder,
  });

  final String id;
  final String vehicleCategory;
  final String itemCode;
  final String itemLabel;
  final bool isRequired;
  final int sortOrder;

  factory InspectionTemplateModel.fromJson(Map<String, dynamic> json) =>
      InspectionTemplateModel(
        id: json['id'] as String,
        vehicleCategory: (json['vehicle_category'] as String?) ?? 'MPV',
        itemCode: (json['item_code'] as String?) ?? '',
        itemLabel: (json['item_label'] as String?) ?? '',
        isRequired: (json['is_required'] as bool?) ?? true,
        sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      );
}

class GpsPointPayload {
  const GpsPointPayload({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
      };
}

class ExternalDriverPayload {
  const ExternalDriverPayload({
    required this.name,
    required this.relation,
    required this.phone,
    required this.licenseNo,
    required this.licenseExpiry,
    required this.ktpUrl,
    required this.simUrl,
    required this.waiverAccepted,
  });

  final String name;
  final String relation;
  final String phone;
  final String licenseNo;
  final String licenseExpiry;
  final String ktpUrl;
  final String simUrl;
  final bool waiverAccepted;

  Map<String, dynamic> toJson() => {
        'name': name,
        'relation': relation,
        'phone': phone,
        'license_no': licenseNo,
        'license_expiry': licenseExpiry,
        'ktp_url': ktpUrl,
        'sim_url': simUrl,
        'waiver_accepted': waiverAccepted,
      };
}

class CreateBookingPayload {
  const CreateBookingPayload({
    required this.vehicleId,
    required this.tripPurpose,
    required this.driverMode,
    required this.destination,
    required this.passengerCount,
    required this.startTime,
    required this.endTime,
    this.pickupPoolId,
    this.returnPoolId,
    this.internalDriverId,
    this.notes,
    this.externalDriver,
  });

  final String vehicleId;
  final String? pickupPoolId;
  final String? returnPoolId;
  final String tripPurpose;
  final String driverMode;
  final String? internalDriverId;
  final String destination;
  final int passengerCount;
  final String startTime;
  final String endTime;
  final String? notes;
  final ExternalDriverPayload? externalDriver;

  Map<String, dynamic> toJson() => {
        'vehicle_id': vehicleId,
        if (pickupPoolId != null) 'pickup_pool_id': pickupPoolId,
        if (returnPoolId != null) 'return_pool_id': returnPoolId,
        'trip_purpose': tripPurpose,
        'driver_mode': driverMode,
        if (internalDriverId != null) 'internal_driver_id': internalDriverId,
        'destination': destination,
        'passenger_count': passengerCount,
        'start_time': startTime,
        'end_time': endTime,
        if (notes != null && notes!.isNotEmpty) 'notes': notes,
        if (externalDriver != null) 'external_driver': externalDriver!.toJson(),
      };
}

class HandoverPayload {
  const HandoverPayload({
    required this.vehicleQrCode,
    required this.odometerKm,
    required this.fuelLevelPct,
    required this.checklistResult,
    required this.photoUrls,
    this.cardBalance,
    this.gps,
    this.notes,
    this.inspectionDurationSec,
    this.clientSubmittedAt,
    this.offlineQueued = false,
  });

  final String vehicleQrCode;
  final int odometerKm;
  final int fuelLevelPct;
  final double? cardBalance;
  final Map<String, bool> checklistResult;
  final List<String> photoUrls;
  final GpsPointPayload? gps;
  final String? notes;
  final int? inspectionDurationSec;
  final String? clientSubmittedAt;
  final bool offlineQueued;

  Map<String, dynamic> toJson() => {
        'vehicle_qr_code': vehicleQrCode,
        'odometer_km': odometerKm,
        'fuel_level_pct': fuelLevelPct,
        if (cardBalance != null) 'card_balance': cardBalance,
        'checklist_result': checklistResult,
        'photo_urls': photoUrls,
        if (gps != null) 'gps': gps!.toJson(),
        if (notes != null && notes!.isNotEmpty) 'notes': notes,
        if (inspectionDurationSec != null)
          'inspection_duration_sec': inspectionDurationSec,
        if (clientSubmittedAt != null && clientSubmittedAt!.isNotEmpty)
          'client_submitted_at': clientSubmittedAt,
        'offline_queued': offlineQueued,
      };

  factory HandoverPayload.fromJson(Map<String, dynamic> json) {
    final rawChecklist = json['checklist_result'] as Map<String, dynamic>? ?? {};
    final rawPhotos = json['photo_urls'] as List<dynamic>? ?? const [];
    final rawGps = json['gps'] as Map<String, dynamic>?;
    return HandoverPayload(
      vehicleQrCode: (json['vehicle_qr_code'] ?? '').toString(),
      odometerKm: (json['odometer_km'] as num?)?.toInt() ?? 0,
      fuelLevelPct: (json['fuel_level_pct'] as num?)?.toInt() ?? 0,
      cardBalance: (json['card_balance'] as num?)?.toDouble(),
      checklistResult: rawChecklist.map((k, v) => MapEntry(k, v == true)),
      photoUrls: rawPhotos.map((e) => e.toString()).toList(),
      gps: rawGps != null
          ? GpsPointPayload(
              latitude: (rawGps['latitude'] as num?)?.toDouble() ?? 0,
              longitude: (rawGps['longitude'] as num?)?.toDouble() ?? 0,
            )
          : null,
      notes: json['notes']?.toString(),
      inspectionDurationSec: (json['inspection_duration_sec'] as num?)?.toInt(),
      clientSubmittedAt: json['client_submitted_at']?.toString(),
      offlineQueued: json['offline_queued'] == true,
    );
  }
}

class CreateIncidentPayload {
  const CreateIncidentPayload({
    required this.vehicleId,
    required this.incidentType,
    required this.chronology,
    required this.occurredAt,
    this.location,
  });

  final String vehicleId;
  final String incidentType;
  final String chronology;
  final String occurredAt;
  final GpsPointPayload? location;

  Map<String, dynamic> toJson() => {
        'vehicle_id': vehicleId,
        'incident_type': incidentType,
        'chronology': chronology,
        'occurred_at': occurredAt,
        if (location != null) 'location': location!.toJson(),
        'photo_urls': <String>[],
      };
}

String formatRfc3339Local(DateTime dt) {
  final offset = dt.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final hours = offset.inHours.abs().toString().padLeft(2, '0');
  final mins = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
  final datePart = DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(dt);
  return '$datePart$sign$hours:$mins';
}

String formatDateTimeId(String? iso) {
  if (iso == null || iso.isEmpty) return '-';
  final parsed = DateTime.tryParse(iso)?.toLocal();
  if (parsed == null) return iso;
  return DateFormat('dd MMM yyyy, HH:mm').format(parsed);
}
