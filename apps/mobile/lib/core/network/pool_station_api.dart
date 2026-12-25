import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/asset_models.dart';
import '../models/document_verify_model.dart';
import '../models/booking_print_payload_model.dart';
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
  }) async {
    try {
      await _dio.post<dynamic>(
        '/bookings/$bookingId/check-out',
        data: payload.toJson(),
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> checkIn({
    required String bookingId,
    required HandoverPayload payload,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/bookings/$bookingId/check-in',
        data: payload.toJson(),
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> createIncident(CreateIncidentPayload payload) async {
    try {
      await _dio.post<dynamic>(
        '/incidents',
        data: payload.toJson(),
      );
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
}

final poolStationApiProvider = Provider<PoolStationApi>((ref) {
  return PoolStationApi(ref.watch(dioProvider));
});
