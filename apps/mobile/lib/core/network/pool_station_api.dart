import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../models/asset_models.dart';
import '../models/document_verify_model.dart';
import '../models/booking_print_payload_model.dart';
import '../models/sop_workflow_models.dart';
import '../models/models.dart';
import '../models/rbac_models.dart';
import 'api_error.dart';
import 'dio_client.dart';

typedef JsonMap = Map<String, dynamic>;

class PoolStationApi {
  PoolStationApi(this._dio);

  final Dio _dio;

  ApiException _unwrapError(DioException err) {
    final inner = err.error;
    if (inner is ApiException) return inner;
    return ApiException.fromDio(err);
  }

  Map<String, dynamic> _dataMap(dynamic body) {
    if (body is Map<String, dynamic>) {
      final d = body['data'];
      if (d is Map<String, dynamic>) return d;
    }
    return const <String, dynamic>{};
  }

  List<JsonMap> _dataList(dynamic body) {
    final out = <JsonMap>[];
    if (body is JsonMap) {
      final raw = body['data'];
      if (raw is List<dynamic>) {
        for (final item in raw) {
          if (item is JsonMap) {
            out.add(item);
          }
        }
      }
    }
    return out;
  }

  Future<AuthLoginResult> login({
    required String identifier,
    required String password,
    String deviceName = 'Pool Station Flutter Mobile',
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/auth/login',
        data: <String, dynamic>{
          'identifier': identifier.trim(),
          'email': identifier.trim(),
          'password': password,
          'device_name': deviceName,
          'session_type': 'MOBILE',
        },
      );
      return AuthLoginResult.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post<dynamic>('/auth/logout');
    } catch (_) {
      // tetap bersihkan sesi lokal
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/auth/change-password',
        data: <String, dynamic>{
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<AuthMeModel> getAuthMe() async {
    try {
      final res = await _dio.get<dynamic>('/auth/me');
      return AuthMeModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<List<PoolModel>> getPools() async {
    try {
      final res = await _dio.get<dynamic>('/pools');
      return _dataList(res.data).map(PoolModel.fromJson).toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<List<VehicleModel>> getVehicles({String? ownershipType}) async {
    try {
      final res = await _dio.get<dynamic>(
        '/vehicles',
        queryParameters: {
          'limit': 100,
          if (ownershipType != null && ownershipType.isNotEmpty)
            'ownership_type': ownershipType,
        },
      );
      return _dataList(res.data).map(VehicleModel.fromJson).toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<List<BookingModel>> getBookings({String? status}) async {
    try {
      final res = await _dio.get<dynamic>(
        '/bookings',
        queryParameters: {
          'limit': 100,
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );
      return _dataList(res.data).map(BookingModel.fromJson).toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<BookingModel> createBooking(CreateBookingPayload payload) async {
    try {
      final res = await _dio.post<dynamic>(
        '/bookings',
        data: payload.toJson(),
      );
      return BookingModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<List<AvailableDriverModel>> getAvailableDrivers({
    required String startTime,
    required String endTime,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/drivers/available',
        queryParameters: {'start_time': startTime, 'end_time': endTime},
      );
      return _dataList(res.data).map(AvailableDriverModel.fromJson).toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> approveBooking({
    required String bookingId,
    required String decision,
    String comment = '',
  }) async {
    try {
      await _dio.post<dynamic>(
        '/bookings/$bookingId/approve',
        data: {'decision': decision, 'comment': comment},
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<List<InspectionTemplateModel>> getInspectionTemplates({
    String? vehicleCategory,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/inspection-templates',
        queryParameters: {
          if (vehicleCategory != null && vehicleCategory.isNotEmpty)
            'vehicle_category': vehicleCategory,
        },
      );
      return _dataList(res.data).map(InspectionTemplateModel.fromJson).toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<DocumentVerifyModel> verifyBookingDocumentQr(String qrToken) async {
    try {
      final res = await _dio.get<dynamic>(
        '/bookings/documents/verify',
        queryParameters: {'qr_token': qrToken.trim()},
      );
      return DocumentVerifyModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }
  Future<BookingPrintPayloadModel> getBookingDocumentPayload(
    String bookingId, {
    String type = 'SURAT_JALAN',
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/bookings/$bookingId/documents/payload',
        queryParameters: {'type': type.trim().toUpperCase()},
      );
      return BookingPrintPayloadModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }
  Future<void> checkOut({
    required String bookingId,
    required HandoverPayload payload,
    String? idempotencyKey,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/bookings/$bookingId/check-out',
        data: payload.toJson(),
        options: idempotencyKey != null && idempotencyKey.isNotEmpty
            ? Options(headers: {'Idempotency-Key': idempotencyKey})
            : null,
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> checkIn({
    required String bookingId,
    required HandoverPayload payload,
    String? idempotencyKey,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/bookings/$bookingId/check-in',
        data: payload.toJson(),
        options: idempotencyKey != null && idempotencyKey.isNotEmpty
            ? Options(headers: {'Idempotency-Key': idempotencyKey})
            : null,
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> createIncident(
    CreateIncidentPayload payload, {
    String? idempotencyKey,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/incidents',
        data: payload.toJson(),
        options: idempotencyKey != null && idempotencyKey.isNotEmpty
            ? Options(headers: {'Idempotency-Key': idempotencyKey})
            : null,
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  /// Upload file media lokal untuk tahap 1 OfflineSyncService.
  Future<String> uploadOfflineMediaFile(
    String localFilePath, {
    String category = 'inspections',
  }) async {
    try {
      final filename = localFilePath.split(RegExp(r'[/\\]')).last;
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(localFilePath, filename: filename),
        'category': category,
      });
      final res = await _dio.post<dynamic>(
        '/driver/expenses/upload-receipt',
        data: form,
      );
      final url = (_dataMap(res.data)['receipt_image_url'] ?? '').toString();
      if (url.isEmpty) {
        throw const ApiException(
          statusCode: 500,
          code: 'UPLOAD_FAILED',
          message: 'Server tidak mengembalikan URL foto hasil unggah.',
        );
      }
      return url;
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  /// Eksekusi request utama dari SQLite offline_sync_queue dengan header Idempotency-Key.
  Future<void> executeQueuedRequest({
    required String method,
    required String endpoint,
    required Map<String, dynamic> payload,
    required String idempotencyKey,
  }) async {
    try {
      final upper = method.toUpperCase();
      final opts = Options(
        method: upper,
        headers: {'Idempotency-Key': idempotencyKey},
      );
      await _dio.request<dynamic>(
        endpoint,
        data: payload,
        options: opts,
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  /// Kirim batch titik GPS offline ke POST /api/v1/telemetry/ingest (HTTP 200).
  Future<int> ingestTelemetryBatch({
    required List<Map<String, dynamic>> points,
    required String idempotencyKey,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/telemetry/ingest',
        data: <String, dynamic>{'points': points},
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
      );
      final data = _dataMap(res.data);
      final ingested = data['ingested'];
      if (ingested is int) return ingested;
      if (ingested is num) return ingested.toInt();
      return points.length;
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  // --------------------------------------------------------------------------
  // EAM: Asset Register & QR Stock Opname
  // --------------------------------------------------------------------------

  Future<List<AssetModel>> getAssets({
    String? search,
    String? assetClass,
    String? operationalStatus,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/assets',
        queryParameters: {
          'limit': 200,
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          if (assetClass != null && assetClass.trim().isNotEmpty)
            'asset_class': assetClass.trim(),
          if (operationalStatus != null && operationalStatus.trim().isNotEmpty)
            'operational_status': operationalStatus.trim(),
        },
      );
      return _dataList(res.data).map(AssetModel.fromJson).toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<AssetModel> getAssetByQr(String qrCode) async {
    try {
      final encoded = Uri.encodeComponent(qrCode.trim());
      final res = await _dio.get<dynamic>('/assets/by-qr/$encoded');
      return AssetModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<List<OpnameSessionModel>> getOpnameSessions({String? status}) async {
    try {
      final res = await _dio.get<dynamic>(
        '/assets/opname/sessions',
        queryParameters: {
          if (status != null && status.trim().isNotEmpty)
            'status': status.trim(),
        },
      );
      return _dataList(res.data).map(OpnameSessionModel.fromJson).toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<OpnameSessionModel> createOpnameSession({
    required String title,
    String? poolId,
    String? notes,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/assets/opname/sessions',
        data: {
          'title': title.trim(),
          if (poolId != null && poolId.trim().isNotEmpty)
            'pool_id': poolId.trim(),
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
      );
      return OpnameSessionModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<OpnameSessionDetailModel> getOpnameSessionDetail(
    String sessionId,
  ) async {
    try {
      final res = await _dio.get<dynamic>('/assets/opname/sessions/$sessionId');
      return OpnameSessionDetailModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<OpnameSessionModel> updateOpnameSessionStatus(
    String sessionId,
    String status, {
    String? notes,
  }) async {
    try {
      final res = await _dio.patch<dynamic>(
        '/assets/opname/sessions/$sessionId/status',
        data: {
          'status': status,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
      );
      return OpnameSessionModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<OpnameScanModel> recordOpnameScan(
    String sessionId,
    RecordOpnameScanPayload payload,
  ) async {
    try {
      final res = await _dio.post<dynamic>(
        '/assets/opname/sessions/$sessionId/scans',
        data: payload.toJson(),
      );
      return OpnameScanModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  // ---- SOP Final v2.7 (Driver Pre/Post Inspection, Pos Security Gate & GPS Heartbeat) ----

  String resolveServerMediaUrl(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final base = AppConfig.apiBaseUrl.replaceAll(RegExp(r'/api/v1/?$'), '');
    return trimmed.startsWith('/') ? '$base$trimmed' : '$base/$trimmed';
  }

  Future<DriverNotificationFeed> getDriverNotifications({
    bool unreadOnly = false,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/driver/notifications',
        queryParameters: {
          if (unreadOnly) 'unread_only': 'true',
        },
      );
      return DriverNotificationFeed.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> markDriverNotificationRead(String notificationId) async {
    try {
      await _dio.post<dynamic>('/driver/notifications/$notificationId/read');
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> markAllDriverNotificationsRead() async {
    try {
      await _dio.post<dynamic>('/driver/notifications/read-all');
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<JsonMap> acknowledgeDriverTask({
    required String kind, // 'pool' | 'assignment'
    required String taskId,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/driver/tasks/$kind/$taskId/acknowledge',
      );
      return _dataMap(res.data);
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<JsonMap> appealDriverTask({
    required String kind, // 'pool' | 'assignment'
    required String taskId,
    required String category,
    required String reason,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/driver/tasks/$kind/$taskId/appeal',
        data: <String, dynamic>{
          'category': category.trim().toUpperCase(),
          'reason': reason.trim(),
        },
      );
      return _dataMap(res.data);
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<DriverUnifiedScheduleModel> getDriverUnifiedSchedule({
    DateTime? from,
    DateTime? to,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/driver/schedule',
        queryParameters: {
          if (from != null) 'from': from.toUtc().toIso8601String(),
          if (to != null) 'to': to.toUtc().toIso8601String(),
        },
      );
      return DriverUnifiedScheduleModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<DriverJobHistoryResponse> getDriverJobHistory({
    String status = 'ALL',
    int limit = 60,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/driver/history',
        queryParameters: {
          if (status.trim().isNotEmpty && status.toUpperCase() != 'ALL')
            'status': status.trim().toUpperCase(),
          'limit': limit,
        },
      );
      return DriverJobHistoryResponse.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<String> uploadExpenseReceipt({
    required List<int> bytes,
    required String filename,
    String? bookingId,
    String? driverAssignmentId,
    String? tripCode,
    String? expenseCategory,
  }) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
        'category': 'receipts',
        if (bookingId != null && bookingId.trim().isNotEmpty)
          'booking_id': bookingId.trim(),
        if (driverAssignmentId != null && driverAssignmentId.trim().isNotEmpty)
          'driver_assignment_id': driverAssignmentId.trim(),
        if (tripCode != null && tripCode.trim().isNotEmpty)
          'trip_code': tripCode.trim(),
        if (expenseCategory != null && expenseCategory.trim().isNotEmpty)
          'expense_category': expenseCategory.trim().toUpperCase(),
      });
      final res = await _dio.post<dynamic>(
        '/driver/expenses/upload-receipt',
        data: form,
      );
      final url = (_dataMap(res.data)['receipt_image_url'] ?? '').toString();
      if (url.isEmpty) {
        throw const ApiException(
          statusCode: 500,
          code: 'UPLOAD_FAILED',
          message: 'Server tidak mengembalikan URL foto nota.',
        );
      }
      return url;
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<DriverExpenseListResponse> getDriverExpenses({
    String? category,
    String? bookingId,
    String? taskCode,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/driver/expenses',
        queryParameters: {
          if (category != null && category.trim().isNotEmpty)
            'category': category.trim().toUpperCase(),
          if (bookingId != null && bookingId.trim().isNotEmpty)
            'booking_id': bookingId.trim(),
          if (taskCode != null && taskCode.trim().isNotEmpty)
            'task_code': taskCode.trim(),
        },
      );
      return DriverExpenseListResponse.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<DriverExpenseReportModel> createDriverExpense({
    required String taskKind, // 'POOL_BOOKING' | 'DRIVER_ASSIGNMENT'
    String? bookingId,
    String? driverAssignmentId,
    required String expenseCategory,
    required double amount,
    double? liters,
    String? fuelTypeCode,
    double? unitPricePerLiter,
    bool isFullTank = false,
    String? merchantName,
    String? description,
    required String receiptImageUrl,
    String billedTo = 'COMPANY',
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/driver/expenses',
        data: <String, dynamic>{
          'task_kind': taskKind,
          if (bookingId != null && bookingId.isNotEmpty)
            'booking_id': bookingId,
          if (driverAssignmentId != null && driverAssignmentId.isNotEmpty)
            'driver_assignment_id': driverAssignmentId,
          'expense_category': expenseCategory.trim().toUpperCase(),
          'amount': amount,
          if (liters != null && liters > 0) 'liters': liters,
          if (fuelTypeCode != null && fuelTypeCode.trim().isNotEmpty)
            'fuel_type_code': fuelTypeCode.trim().toUpperCase(),
          if (unitPricePerLiter != null && unitPricePerLiter > 0)
            'unit_price_per_liter': unitPricePerLiter,
          'is_full_tank': isFullTank,
          if (merchantName != null && merchantName.trim().isNotEmpty)
            'merchant_name': merchantName.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
          'receipt_image_url': receiptImageUrl.trim(),
          'billed_to': billedTo.trim().toUpperCase(),
        },
      );
      return DriverExpenseReportModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<DriverExpenseReportModel> updateDriverExpense({
    required String expenseId,
    String? expenseCategory,
    double? amount,
    double? liters,
    String? fuelTypeCode,
    double? unitPricePerLiter,
    bool? isFullTank,
    String? merchantName,
    String? description,
    String? receiptImageUrl,
    String? billedTo,
  }) async {
    try {
      final res = await _dio.patch<dynamic>(
        '/driver/expenses/$expenseId',
        data: <String, dynamic>{
          if (expenseCategory != null)
            'expense_category': expenseCategory.trim().toUpperCase(),
          if (amount != null) 'amount': amount,
          if (liters != null) 'liters': liters,
          if (fuelTypeCode != null)
            'fuel_type_code': fuelTypeCode.trim().toUpperCase(),
          if (unitPricePerLiter != null)
            'unit_price_per_liter': unitPricePerLiter,
          if (isFullTank != null) 'is_full_tank': isFullTank,
          if (merchantName != null) 'merchant_name': merchantName.trim(),
          if (description != null) 'description': description.trim(),
          if (receiptImageUrl != null && receiptImageUrl.trim().isNotEmpty)
            'receipt_image_url': receiptImageUrl.trim(),
          if (billedTo != null) 'billed_to': billedTo.trim().toUpperCase(),
        },
      );
      return DriverExpenseReportModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<TrackingConfigModel> getTrackingConfig({
    String? vehicleId,
    String? driverMode,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/geo/tracking-config',
        queryParameters: <String, dynamic>{
          if (vehicleId != null && vehicleId.trim().isNotEmpty)
            'vehicle_id': vehicleId.trim(),
          if (driverMode != null && driverMode.trim().isNotEmpty)
            'driver_mode': driverMode.trim().toUpperCase(),
        },
      );
      return TrackingConfigModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<List<FuelTypeRefModel>> getFuelTypeReferences() async {
    try {
      final res = await _dio.get<dynamic>(
        '/references',
        queryParameters: <String, dynamic>{
          'category': 'FUEL_TYPE',
          'is_active': true,
        },
      );
      return _dataList(res.data)
          .map(FuelTypeRefModel.fromJson)
          .where((f) => f.code.isNotEmpty)
          .toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<List<SopWorkflowModel>> getSopDriverTasks({
    bool includeAllForAdmin = false,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/sop/driver/tasks',
        queryParameters: {
          if (includeAllForAdmin) 'scope': 'all',
        },
      );
      return _dataList(res.data).map(SopWorkflowModel.fromJson).toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<List<DriverAssignmentModel>> getDriverAssignments({
    bool mine = true,
    String? status,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/driver-assignments',
        queryParameters: {
          if (mine) 'mine': 'true',
          if (status != null && status.trim().isNotEmpty)
            'status': status.trim(),
          'limit': 50,
        },
      );
      return _dataList(res.data).map(DriverAssignmentModel.fromJson).toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<DriverAssignmentModel> updateDriverAssignmentStatus({
    required String assignmentId,
    required String status,
    String? reason,
    int? odometerKm,
    int? fuelLevelPct,
    String? notes,
    Map<String, bool>? documentChecklist,
    List<String>? photoUrls,
    bool? readyConfirmed,
    int? preflightDurationSec,
    bool? preflightDeclaration,
    List<String>? acknowledgedOpenIssueIds,
    String? driverClearanceStatus,
    List<DamagePinModel>? preflightDamagePins,
    List<DamagePinModel>? postflightDamagePins,
  }) async {
    try {
      final res = await _dio.patch<dynamic>(
        '/driver-assignments/$assignmentId/status',
        data: <String, dynamic>{
          'status': status,
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
          if (odometerKm != null) 'odometer_km': odometerKm,
          if (fuelLevelPct != null) 'fuel_level_pct': fuelLevelPct,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          if (documentChecklist != null && documentChecklist.isNotEmpty)
            'document_checklist': documentChecklist,
          if (photoUrls != null && photoUrls.isNotEmpty)
            'photo_urls': photoUrls,
          if (readyConfirmed != null) 'ready_confirmed': readyConfirmed,
          if (preflightDurationSec != null)
            'preflight_duration_sec': preflightDurationSec,
          if (preflightDeclaration != null)
            'preflight_declaration': preflightDeclaration,
          if (acknowledgedOpenIssueIds != null &&
              acknowledgedOpenIssueIds.isNotEmpty)
            'acknowledged_open_issue_ids': acknowledgedOpenIssueIds,
          if (driverClearanceStatus != null &&
              driverClearanceStatus.trim().isNotEmpty)
            'driver_clearance_status':
                driverClearanceStatus.trim().toUpperCase(),
          if (preflightDamagePins != null)
            'preflight_damage_pins':
                preflightDamagePins.map((p) => p.toJson()).toList(),
          if (postflightDamagePins != null)
            'postflight_damage_pins':
                postflightDamagePins.map((p) => p.toJson()).toList(),
        },
      );
      return DriverAssignmentModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<JsonMap> createVehicleIssue({
    required String vehicleId,
    String? bookingId,
    required String category,
    required String title,
    String? description,
    String priority = 'MEDIUM',
    bool isUnsafeToDrive = false,
    int? odometerKm,
    List<String> photoUrls = const [],
    String? idempotencyKey,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/issues',
        data: <String, dynamic>{
          'vehicle_id': vehicleId,
          if (bookingId != null && bookingId.trim().isNotEmpty)
            'booking_id': bookingId.trim(),
          'source': 'DRIVER_REPORT',
          'category': category.trim().toUpperCase(),
          'title': title.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
          'priority': priority.trim().toUpperCase(),
          'is_unsafe_to_drive': isUnsafeToDrive,
          if (odometerKm != null && odometerKm > 0) 'odometer_km': odometerKm,
          'photo_urls': photoUrls,
        },
        options: idempotencyKey != null && idempotencyKey.isNotEmpty
            ? Options(headers: {'Idempotency-Key': idempotencyKey})
            : null,
      );
      return _dataMap(res.data);
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<JsonMap> createTripExpense({
    required String bookingId,
    required String expenseType,
    required double amount,
    double? liters,
    String billedTo = 'COMPANY',
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/bookings/$bookingId/expenses',
        data: <String, dynamic>{
          'expense_type': expenseType.trim().toUpperCase(),
          'amount': amount,
          if (liters != null && liters > 0) 'liters': liters,
          'billed_to': billedTo.trim().toUpperCase(),
        },
      );
      return _dataMap(res.data);
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<SopWorkflowModel> getSopBookingWorkflow(String bookingId) async {
    try {
      final res = await _dio.get<dynamic>('/sop/bookings/$bookingId/workflow');
      return SopWorkflowModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<String> uploadMediaBytes({
    required List<int> bytes,
    required String filename,
    String category = 'inspections',
    String? bookingId,
    String? driverAssignmentId,
    String? tripCode,
    String? expenseCategory,
  }) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
        'category': category,
        if (bookingId != null && bookingId.trim().isNotEmpty)
          'booking_id': bookingId.trim(),
        if (driverAssignmentId != null && driverAssignmentId.trim().isNotEmpty)
          'driver_assignment_id': driverAssignmentId.trim(),
        if (tripCode != null && tripCode.trim().isNotEmpty)
          'trip_code': tripCode.trim(),
        if (expenseCategory != null && expenseCategory.trim().isNotEmpty)
          'expense_category': expenseCategory.trim().toUpperCase(),
      });
      final res = await _dio.post<dynamic>(
        '/media/upload?category=${Uri.encodeQueryComponent(category)}',
        data: form,
      );
      final map = _dataMap(res.data);
      final url = (map['media_url'] ?? map['receipt_image_url'] ?? '').toString();
      if (url.isEmpty) {
        throw const ApiException(
          statusCode: 500,
          code: 'UPLOAD_FAILED',
          message: 'Server tidak mengembalikan URL media.',
        );
      }
      return url;
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<PreflightContextModel> getPreflightContext({
    required String kind, // 'pool' | 'assignment'
    required String taskId,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/sop/preflight-context',
        queryParameters: {'kind': kind, 'id': taskId},
      );
      return PreflightContextModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> driverVerifyIssue({
    required String issueId,
    String note = '',
  }) async {
    try {
      await _dio.post<dynamic>(
        '/issues/$issueId/driver-verify',
        data: <String, dynamic>{'note': note.trim()},
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<SopWorkflowModel> submitSopPreCheckout({
    required String bookingId,
    required int odometerKm,
    required int fuelLevelPct,
    required double etollBalance,
    required Map<String, bool> checklist,
    Map<String, bool>? documentChecklist,
    String notes = '',
    bool readyConfirmed = true,
    int? preflightDurationSec,
    bool? preflightDeclaration,
    List<String>? acknowledgedOpenIssueIds,
    List<DamagePinModel>? preflightDamagePins,
    required List<String> photoUrls,
    String channel = 'DRIVER_APP',
    String? idempotencyKey,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/sop/bookings/$bookingId/pre-checkout',
        data: <String, dynamic>{
          'odometer_km': odometerKm,
          'fuel_level_pct': fuelLevelPct,
          'etoll_balance': etollBalance,
          'checklist': checklist,
          if (documentChecklist != null && documentChecklist.isNotEmpty)
            'document_checklist': documentChecklist,
          if (notes.trim().isNotEmpty) 'notes': notes.trim(),
          'ready_confirmed': readyConfirmed,
          if (preflightDurationSec != null)
            'preflight_duration_sec': preflightDurationSec,
          if (preflightDeclaration != null)
            'preflight_declaration': preflightDeclaration,
          if (acknowledgedOpenIssueIds != null &&
              acknowledgedOpenIssueIds.isNotEmpty)
            'acknowledged_open_issue_ids': acknowledgedOpenIssueIds,
          if (preflightDamagePins != null)
            'preflight_damage_pins':
                preflightDamagePins.map((p) => p.toJson()).toList(),
          'photo_urls': photoUrls,
          'channel': channel,
        },
        options: idempotencyKey != null && idempotencyKey.isNotEmpty
            ? Options(headers: {'Idempotency-Key': idempotencyKey})
            : null,
      );
      return SopWorkflowModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<SopWorkflowModel> gateConfirmCheckout({
    required String qrToken,
    required bool keysHandedOver,
    String notes = '',
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/sop/gate/confirm-checkout',
        data: <String, dynamic>{
          'qr_token': qrToken.trim(),
          'keys_handed_over': keysHandedOver,
          if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
      );
      return SopWorkflowModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<SopWorkflowModel> gateScanReturn({
    required String vehicleQrCode,
    String notes = '',
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/sop/gate/scan-return',
        data: <String, dynamic>{
          'vehicle_qr_code': vehicleQrCode.trim(),
          if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
      );
      return SopWorkflowModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<SopWorkflowModel> submitSopPostCheckin({
    required String bookingId,
    required int odometerKm,
    required int fuelLevelPct,
    required double etollBalance,
    required List<String> photoUrls,
    String notes = '',
    String? driverClearanceStatus,
    List<DamagePinModel>? postflightDamagePins,
    String? idempotencyKey,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/sop/bookings/$bookingId/post-checkin',
        data: <String, dynamic>{
          'odometer_km': odometerKm,
          'fuel_level_pct': fuelLevelPct,
          'etoll_balance': etollBalance,
          'photo_urls': photoUrls,
          if (notes.trim().isNotEmpty) 'notes': notes.trim(),
          if (driverClearanceStatus != null &&
              driverClearanceStatus.trim().isNotEmpty)
            'driver_clearance_status':
                driverClearanceStatus.trim().toUpperCase(),
          if (postflightDamagePins != null)
            'postflight_damage_pins':
                postflightDamagePins.map((p) => p.toJson()).toList(),
        },
        options: idempotencyKey != null && idempotencyKey.isNotEmpty
            ? Options(headers: {'Idempotency-Key': idempotencyKey})
            : null,
      );
      return SopWorkflowModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<SopWorkflowModel> confirmSopKeyReturn({
    required String bookingId,
    required bool keysReceived,
    required bool stnkReceived,
    required bool etollReceived,
    String notes = '',
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/sop/bookings/$bookingId/confirm-key-return',
        data: <String, dynamic>{
          'keys_received': keysReceived,
          'stnk_received': stnkReceived,
          'etoll_received': etollReceived,
          if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
      );
      return SopWorkflowModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<SopJsonMap> sendSopTelemetryHeartbeat({
    required String bookingId,
    required String eventType,
    double? latitude,
    double? longitude,
    double? speedKmh,
    double? heading,
    int? batteryLevel,
    bool? isCharging,
    bool? isMockLocation,
    List<SopTelemetryPoint> points = const [],
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/sop/telemetry/heartbeat',
        data: <String, dynamic>{
          'booking_id': bookingId,
          'event_type': eventType,
          if (latitude != null) 'latitude': latitude,
          if (longitude != null) 'longitude': longitude,
          if (speedKmh != null) 'speed_kmh': speedKmh,
          if (heading != null) 'heading': heading,
          if (batteryLevel != null) 'battery_level': batteryLevel,
          if (isCharging != null) 'is_charging': isCharging,
          if (isMockLocation != null) 'is_mock_location': isMockLocation,
          if (points.isNotEmpty)
            'points': points.map((p) => p.toJson()).toList(),
        },
      );
      return _dataMap(res.data);
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<SopComplianceSummaryModel> getSopUserCompliance(String userId) async {
    try {
      final res = await _dio.get<dynamic>('/sop/users/$userId/compliance');
      return SopComplianceSummaryModel.fromJson(_dataMap(res.data));
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> clarifySopCompliance({
    required String logId,
    required String explanation,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/sop/compliance/$logId/clarify',
        data: <String, dynamic>{'explanation': explanation.trim()},
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> registerPushDevice({
    required String fcmToken,
    String platform = 'ANDROID',
    String deviceName = 'Pool Station Android',
    String appVersion = '1.0.0',
  }) async {
    try {
      await _dio.post<dynamic>(
        '/push/devices/register',
        data: <String, dynamic>{
          'fcm_token': fcmToken.trim(),
          'platform': platform.trim().toUpperCase(),
          'device_name': deviceName.trim(),
          'app_version': appVersion.trim(),
        },
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> unregisterPushDevice(String fcmToken) async {
    try {
      await _dio.post<dynamic>(
        '/push/devices/unregister',
        data: <String, dynamic>{'fcm_token': fcmToken.trim()},
      );
    } catch (_) {
      // best effort saat logout
    }
  }
}
final poolStationApiProvider = Provider<PoolStationApi>((ref) {
  return PoolStationApi(ref.watch(dioProvider));
});
