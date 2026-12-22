import 'package:dio/dio.dart';

/// Parsed error matching `components.schemas.ApiError` in `docs/openapi.yaml`.
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
  });

  final int statusCode;
  final String code;
  final String message;

  bool get isNetworkError => statusCode == 0;

  factory ApiException.fromDio(DioException err) {
    final status = err.response?.statusCode ?? 0;
    final data = err.response?.data;

    if (data is Map<String, dynamic>) {
      final errorObj = data['error'];
      if (errorObj is Map<String, dynamic>) {
        return ApiException(
          statusCode: status,
          code: (errorObj['code'] as String?) ?? 'HTTP_$status',
          message: (errorObj['message'] as String?) ??
              'Permintaan gagal dengan status HTTP $status.',
        );
      }
    }

    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(
          statusCode: 0,
          code: 'TIMEOUT',
          message: 'Koneksi ke server Pool Station melebihi batas waktu.',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          statusCode: 0,
          code: 'NETWORK_ERROR',
          message:
              'Tidak dapat terhubung ke server API. Periksa koneksi atau base URL.',
        );
      default:
        return ApiException(
          statusCode: status,
          code: status == 0 ? 'UNKNOWN_ERROR' : 'HTTP_$status',
          message: err.message ?? 'Terjadi kesalahan saat menghubungi server.',
        );
    }
  }

  @override
  String toString() => '[$code] $message';
}
