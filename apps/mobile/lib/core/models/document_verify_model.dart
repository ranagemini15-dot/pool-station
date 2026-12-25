class DocumentVerifyModel {
  const DocumentVerifyModel({
    required this.valid,
    required this.reason,
    this.bookingId = '',
    this.bookingCode = '',
    this.status = '',
    this.plateNumber = '',
    this.driverMode = '',
    this.driverName = '',
    this.destination = '',
    this.plannedEndTime,
  });

  final bool valid;
  final String reason;
  final String bookingId;
  final String bookingCode;
  final String status;
  final String plateNumber;
  final String driverMode;
  final String driverName;
  final String destination;
  final DateTime? plannedEndTime;

  factory DocumentVerifyModel.fromJson(Map<String, dynamic> json) {
    DateTime? parsedEnd;
    final rawEnd = json['planned_end_time'];
    if (rawEnd is String && rawEnd.trim().isNotEmpty) {
      parsedEnd = DateTime.tryParse(rawEnd);
    }

    return DocumentVerifyModel(
      valid: json['valid'] == true,
      reason: (json['reason'] ?? '').toString(),
      bookingId: (json['booking_id'] ?? '').toString(),
      bookingCode: (json['booking_code'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      plateNumber: (json['plate_number'] ?? '').toString(),
      driverMode: (json['driver_mode'] ?? '').toString(),
      driverName: (json['driver_name'] ?? '').toString(),
      destination: (json['destination'] ?? '').toString(),
      plannedEndTime: parsedEnd,
    );
  }
}
