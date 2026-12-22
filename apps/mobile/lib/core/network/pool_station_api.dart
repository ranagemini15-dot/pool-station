import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import 'api_error.dart';
import 'dio_client.dart';

class PoolStationApi {
  PoolStationApi(this._dio);

  final Dio _dio;

  ApiException _unwrapError(DioException err) {
    final inner = err.error;
    if (inner is ApiException) return inner;
    return ApiException.fromDio(err);
  }

  Future<List<PoolModel>> getPools() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/pools');
      final list = (res.data?['data'] as List<dynamic>?) ?? const [];
      return list
          .map((e) => PoolModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<List<VehicleModel>> getVehicles({String? ownershipType}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/vehicles',
        queryParameters: {
          'limit': 100,
          if (ownershipType != null && ownershipType.isNotEmpty)
            'ownership_type': ownershipType,
        },
      );
      final list = (res.data?['data'] as List<dynamic>?) ?? const [];
      return list
          .map((e) => VehicleModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<List<BookingModel>> getBookings({String? status}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/bookings',
        queryParameters: {
          'limit': 100,
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );
      final list = (res.data?['data'] as List<dynamic>?) ?? const [];
      return list
          .map((e) => BookingModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<BookingModel> createBooking(CreateBookingPayload payload) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/bookings',
        data: payload.toJson(),
      );
      return BookingModel.fromJson(
        (res.data?['data'] as Map<String, dynamic>?) ?? const {},
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<List<AvailableDriverModel>> getAvailableDrivers({
    required String startTime,
    required String endTime,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/drivers/available',
        queryParameters: {'start_time': startTime, 'end_time': endTime},
      );
      final list = (res.data?['data'] as List<dynamic>?) ?? const [];
      return list
          .map((e) => AvailableDriverModel.fromJson(e as Map<String, dynamic>))
          .toList();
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
      await _dio.post<Map<String, dynamic>>(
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
      final res = await _dio.get<Map<String, dynamic>>(
        '/inspection-templates',
        queryParameters: {
          if (vehicleCategory != null && vehicleCategory.isNotEmpty)
            'vehicle_category': vehicleCategory,
        },
      );
      final list = (res.data?['data'] as List<dynamic>?) ?? const [];
      return list
          .map(
            (e) => InspectionTemplateModel.fromJson(e as Map<String, dynamic>),
          )
          .toList();
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> checkOut({
    required String bookingId,
    required HandoverPayload payload,
  }) async {
    try {
      await _dio.post<Map<String, dynamic>>(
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
      await _dio.post<Map<String, dynamic>>(
        '/bookings/$bookingId/check-in',
        data: payload.toJson(),
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }

  Future<void> createIncident(CreateIncidentPayload payload) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/incidents',
        data: payload.toJson(),
      );
    } on DioException catch (e) {
      throw _unwrapError(e);
    }
  }
}

final poolStationApiProvider = Provider<PoolStationApi>((ref) {
  return PoolStationApi(ref.watch(dioProvider));
});
