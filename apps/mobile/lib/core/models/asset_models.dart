typedef AssetJsonMap = Map<String, dynamic>;

AssetJsonMap _asJsonMap(dynamic v) {
  if (v is AssetJsonMap) return v;
  return const <String, dynamic>{};
}

List<AssetJsonMap> _asJsonList(dynamic v) {
  final out = <AssetJsonMap>[];
  if (v is List<dynamic>) {
    for (final item in v) {
      if (item is AssetJsonMap) out.add(item);
    }
  }
  return out;
}

String _str(dynamic v, [String fallback = '']) {
  final s = (v ?? '').toString().trim();
  return s.isEmpty ? fallback : s;
}

String? _optStr(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

int _intVal(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse((v ?? '').toString()) ?? 0;
}

int? _optInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

double _doubleVal(dynamic v) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse((v ?? '').toString()) ?? 0;
}

DateTime? _dateVal(dynamic v) {
  if (v is String && v.trim().isNotEmpty) {
    return DateTime.tryParse(v.trim());
  }
  return null;
}

class AssetModel {
  const AssetModel({
    required this.id,
    required this.assetCode,
    required this.qrCode,
    required this.name,
    required this.assetClass,
    required this.operationalStatus,
    required this.conditionStatus,
    this.poolId,
    this.locationNote,
    this.vehicleId,
    this.erpAssOid,
    this.erpAssId,
    this.acquisitionCost = 0,
    this.bookValue = 0,
    this.monthlyDepreciation = 0,
    this.lastOpnameAt,
    this.notes,
    this.isActive = true,
  });

  final String id;
  final String assetCode;
  final String qrCode;
  final String name;
  final String assetClass;
  final String operationalStatus;
  final String conditionStatus;
  final String? poolId;
  final String? locationNote;
  final String? vehicleId;
  final String? erpAssOid;
  final int? erpAssId;
  final double acquisitionCost;
  final double bookValue;
  final double monthlyDepreciation;
  final DateTime? lastOpnameAt;
  final String? notes;
  final bool isActive;

  bool get isErpLinked =>
      (erpAssOid != null && erpAssOid!.isNotEmpty) || erpAssId != null;

  factory AssetModel.fromJson(AssetJsonMap json) {
    return AssetModel(
      id: _str(json['id']),
      assetCode: _str(json['asset_code']),
      qrCode: _str(json['qr_code']),
      name: _str(json['name'], '-'),
      assetClass: _str(json['asset_class'], 'EQUIPMENT'),
      operationalStatus: _str(json['operational_status'], 'ACTIVE'),
      conditionStatus: _str(json['condition_status'], 'GOOD'),
      poolId: _optStr(json['pool_id']),
      locationNote: _optStr(json['location_note']),
      vehicleId: _optStr(json['vehicle_id']),
      erpAssOid: _optStr(json['erp_ass_oid']),
      erpAssId: _optInt(json['erp_ass_id']),
      acquisitionCost: _doubleVal(json['acquisition_cost']),
      bookValue: _doubleVal(json['book_value']),
      monthlyDepreciation: _doubleVal(json['monthly_depreciation']),
      lastOpnameAt: _dateVal(json['last_opname_at']),
      notes: _optStr(json['notes']),
      isActive: json['is_active'] != false,
    );
  }
}

class OpnameSessionModel {
  const OpnameSessionModel({
    required this.id,
    required this.sessionCode,
    required this.title,
    required this.status,
    this.poolId,
    this.notes,
    this.createdAt,
    this.completedAt,
  });

  final String id;
  final String sessionCode;
  final String title;
  final String status;
  final String? poolId;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? completedAt;

  bool get isClosed =>
      status.toUpperCase() == 'COMPLETED' ||
      status.toUpperCase() == 'CANCELLED';

  factory OpnameSessionModel.fromJson(AssetJsonMap json) {
    return OpnameSessionModel(
      id: _str(json['id']),
      sessionCode: _str(json['session_code']),
      title: _str(json['title'], 'Sesi Opname'),
      status: _str(json['status'], 'OPEN'),
      poolId: _optStr(json['pool_id']),
      notes: _optStr(json['notes']),
      createdAt: _dateVal(json['created_at']),
      completedAt: _dateVal(json['completed_at']),
    );
  }
}

class OpnameScanModel {
  const OpnameScanModel({
    required this.id,
    required this.sessionId,
    required this.assetId,
    required this.assetCode,
    required this.assetName,
    required this.assetClass,
    required this.foundStatus,
    required this.conditionStatus,
    required this.recommendedErpAction,
    this.notes,
    this.scannedAt,
  });

  final String id;
  final String sessionId;
  final String assetId;
  final String assetCode;
  final String assetName;
  final String assetClass;
  final String foundStatus;
  final String conditionStatus;
  final String recommendedErpAction;
  final String? notes;
  final DateTime? scannedAt;

  factory OpnameScanModel.fromJson(AssetJsonMap json) {
    return OpnameScanModel(
      id: _str(json['id']),
      sessionId: _str(json['session_id']),
      assetId: _str(json['asset_id']),
      assetCode: _str(json['asset_code']),
      assetName: _str(json['asset_name'], '-'),
      assetClass: _str(json['asset_class']),
      foundStatus: _str(json['found_status'], 'MATCH'),
      conditionStatus: _str(json['condition_status'], 'GOOD'),
      recommendedErpAction: _str(json['recommended_erp_action'], 'NONE'),
      notes: _optStr(json['notes']),
      scannedAt: _dateVal(json['scanned_at']) ?? _dateVal(json['created_at']),
    );
  }
}

class OpnameSessionDetailModel {
  const OpnameSessionDetailModel({
    required this.session,
    required this.scans,
    required this.totalScanned,
    required this.matchedCount,
    required this.exceptionCount,
  });

  final OpnameSessionModel session;
  final List<OpnameScanModel> scans;
  final int totalScanned;
  final int matchedCount;
  final int exceptionCount;

  factory OpnameSessionDetailModel.fromJson(AssetJsonMap json) {
    final scans =
        _asJsonList(json['scans']).map(OpnameScanModel.fromJson).toList();
    return OpnameSessionDetailModel(
      session: OpnameSessionModel.fromJson(_asJsonMap(json['session'])),
      scans: scans,
      totalScanned: _intVal(json['total_scanned']),
      matchedCount: _intVal(json['matched_count']),
      exceptionCount: _intVal(json['exception_count']),
    );
  }
}

class RecordOpnameScanPayload {
  const RecordOpnameScanPayload({
    this.assetId,
    this.qrCode,
    required this.foundStatus,
    required this.conditionStatus,
    required this.recommendedErpAction,
    this.autoQueueErpOutbox = false,
    this.notes,
  });

  final String? assetId;
  final String? qrCode;
  final String foundStatus;
  final String conditionStatus;
  final String recommendedErpAction;
  final bool autoQueueErpOutbox;
  final String? notes;

  AssetJsonMap toJson() {
    return <String, dynamic>{
      if (assetId != null && assetId!.trim().isNotEmpty)
        'asset_id': assetId!.trim(),
      if (qrCode != null && qrCode!.trim().isNotEmpty)
        'qr_code': qrCode!.trim(),
      'found_status': foundStatus,
      'condition_status': conditionStatus,
      'recommended_erp_action': recommendedErpAction,
      'auto_queue_erp_outbox': autoQueueErpOutbox,
      if (notes != null && notes!.trim().isNotEmpty) 'notes': notes!.trim(),
    };
  }
}
