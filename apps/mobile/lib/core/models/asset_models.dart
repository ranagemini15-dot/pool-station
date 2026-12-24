class AssetModel {
  const AssetModel({
    required this.id,
    required this.assetCode,
    required this.qrCode,
    required this.name,
    required this.assetClass,
    required this.operationalStatus,
    required this.conditionStatus,
    required this.acquisitionCost,
    required this.bookValue,
    required this.monthlyDepreciation,
    required this.isActive,
    this.poolId,
    this.locationNote,
    this.custodianUserId,
    this.vehicleId,
    this.erpAssOid,
    this.erpAssId,
    this.lastOpnameAt,
    this.notes,
  });

  final String id;
  final String assetCode;
  final String qrCode;
  final String name;
  final String assetClass;
  final String operationalStatus;
  final String conditionStatus;
  final double acquisitionCost;
  final double bookValue;
  final double monthlyDepreciation;
  final bool isActive;
  final String? poolId;
  final String? locationNote;
  final String? custodianUserId;
  final String? vehicleId;
  final String? erpAssOid;
  final int? erpAssId;
  final DateTime? lastOpnameAt;
  final String? notes;

  bool get isLinkedToErp =>
      (erpAssOid != null && erpAssOid!.isNotEmpty) || erpAssId != null;

  factory AssetModel.fromJson(Map<String, dynamic> json) => AssetModel(
        id: (json['id'] as String?) ?? '',
        assetCode: (json['asset_code'] as String?) ?? '',
        qrCode: (json['qr_code'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        assetClass: (json['asset_class'] as String?) ?? 'EQUIPMENT',
        operationalStatus: (json['operational_status'] as String?) ?? 'ACTIVE',
        conditionStatus: (json['condition_status'] as String?) ?? 'GOOD',
        acquisitionCost: (json['acquisition_cost'] as num?)?.toDouble() ?? 0,
        bookValue: (json['book_value'] as num?)?.toDouble() ?? 0,
        monthlyDepreciation:
            (json['monthly_depreciation'] as num?)?.toDouble() ?? 0,
        isActive: (json['is_active'] as bool?) ?? true,
        poolId: json['pool_id'] as String?,
        locationNote: json['location_note'] as String?,
        custodianUserId: json['custodian_user_id'] as String?,
        vehicleId: json['vehicle_id'] as String?,
        erpAssOid: json['erp_ass_oid'] as String?,
        erpAssId: (json['erp_ass_id'] as num?)?.toInt(),
        lastOpnameAt: _parseNullableDate(json['last_opname_at']),
        notes: json['notes'] as String?,
      );
}

class OpnameSessionModel {
  const OpnameSessionModel({
    required this.id,
    required this.sessionCode,
    required this.title,
    required this.status,
    required this.startedAt,
    this.poolId,
    this.completedAt,
    this.notes,
  });

  final String id;
  final String sessionCode;
  final String title;
  final String status;
  final DateTime startedAt;
  final String? poolId;
  final DateTime? completedAt;
  final String? notes;

  bool get isOpenForScan => status == 'OPEN' || status == 'IN_PROGRESS';

  factory OpnameSessionModel.fromJson(Map<String, dynamic> json) =>
      OpnameSessionModel(
        id: (json['id'] as String?) ?? '',
        sessionCode: (json['session_code'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        status: (json['status'] as String?) ?? 'OPEN',
        startedAt: _parseNullableDate(json['started_at']) ?? DateTime.now(),
        poolId: json['pool_id'] as String?,
        completedAt: _parseNullableDate(json['completed_at']),
        notes: json['notes'] as String?,
      );
}

class OpnameScanModel {
  const OpnameScanModel({
    required this.id,
    required this.sessionId,
    required this.assetId,
    required this.assetCode,
    required this.assetName,
    required this.assetClass,
    required this.scannedAt,
    required this.foundStatus,
    required this.conditionStatus,
    required this.recommendedErpAction,
    this.actualPoolId,
    this.notes,
  });

  final String id;
  final String sessionId;
  final String assetId;
  final String assetCode;
  final String assetName;
  final String assetClass;
  final DateTime scannedAt;
  final String foundStatus;
  final String conditionStatus;
  final String recommendedErpAction;
  final String? actualPoolId;
  final String? notes;

  bool get isException => foundStatus != 'MATCH';

  factory OpnameScanModel.fromJson(Map<String, dynamic> json) =>
      OpnameScanModel(
        id: (json['id'] as String?) ?? '',
        sessionId: (json['session_id'] as String?) ?? '',
        assetId: (json['asset_id'] as String?) ?? '',
        assetCode: (json['asset_code'] as String?) ?? '',
        assetName: (json['asset_name'] as String?) ?? '',
        assetClass: (json['asset_class'] as String?) ?? '',
        scannedAt: _parseNullableDate(json['scanned_at']) ?? DateTime.now(),
        foundStatus: (json['found_status'] as String?) ?? 'MATCH',
        conditionStatus: (json['condition_status'] as String?) ?? 'GOOD',
        recommendedErpAction:
            (json['recommended_erp_action'] as String?) ?? 'NONE',
        actualPoolId: json['actual_pool_id'] as String?,
        notes: json['notes'] as String?,
      );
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

  factory OpnameSessionDetailModel.fromJson(Map<String, dynamic> json) {
    final rawSession = json['session'];
    final sessionMap =
        rawSession is Map<String, dynamic> ? rawSession : <String, dynamic>{};

    final rawScans = json['scans'];
    final scans = <OpnameScanModel>[];
    if (rawScans is List<dynamic>) {
      for (final item in rawScans) {
        if (item is Map<String, dynamic>) {
          scans.add(OpnameScanModel.fromJson(item));
        }
      }
    }

    return OpnameSessionDetailModel(
      session: OpnameSessionModel.fromJson(sessionMap),
      scans: scans,
      totalScanned: (json['total_scanned'] as num?)?.toInt() ?? scans.length,
      matchedCount: (json['matched_count'] as num?)?.toInt() ?? 0,
      exceptionCount: (json['exception_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class RecordOpnameScanPayload {
  const RecordOpnameScanPayload({
    this.assetId,
    this.qrCode,
    required this.foundStatus,
    required this.conditionStatus,
    this.actualPoolId,
    this.recommendedErpAction,
    this.autoQueueErpOutbox = false,
    this.notes,
  });

  final String? assetId;
  final String? qrCode;
  final String foundStatus;
  final String conditionStatus;
  final String? actualPoolId;
  final String? recommendedErpAction;
  final bool autoQueueErpOutbox;
  final String? notes;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'found_status': foundStatus,
      'condition_status': conditionStatus,
      'auto_queue_erp_outbox': autoQueueErpOutbox,
    };
    if (assetId != null && assetId!.trim().isNotEmpty) {
      map['asset_id'] = assetId!.trim();
    }
    if (qrCode != null && qrCode!.trim().isNotEmpty) {
      map['qr_code'] = qrCode!.trim();
    }
    if (actualPoolId != null && actualPoolId!.trim().isNotEmpty) {
      map['actual_pool_id'] = actualPoolId!.trim();
    }
    if (recommendedErpAction != null &&
        recommendedErpAction!.trim().isNotEmpty) {
      map['recommended_erp_action'] = recommendedErpAction!.trim();
    }
    if (notes != null && notes!.trim().isNotEmpty) {
      map['notes'] = notes!.trim();
    }
    return map;
  }
}

DateTime? _parseNullableDate(dynamic raw) {
  if (raw == null) return null;
  if (raw is String && raw.trim().isNotEmpty) {
    return DateTime.tryParse(raw.trim())?.toLocal();
  }
  return null;
}

String formatAssetDateTime(DateTime? dt) {
  if (dt == null) return '-';
  final local = dt.toLocal();
  String pad(int n) => n.toString().padLeft(2, '0');
  return '${pad(local.day)}/${pad(local.month)}/${local.year} ${pad(local.hour)}:${pad(local.minute)}';
}

String formatAssetIdr(double amount) {
  final rounded = amount.round();
  final neg = rounded < 0;
  final digits = rounded.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final rem = digits.length - i;
    buf.write(digits[i]);
    if (rem > 1 && rem % 3 == 1) {
      buf.write('.');
    }
  }
  return '${neg ? "-" : ""}Rp ${buf.toString()}';
}
