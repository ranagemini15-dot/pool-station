import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../state/session_provider.dart';
import 'api_error.dart';

/// Shared Dio HTTP client injecting Pool Station multi-tenant headers and
/// parsing `ApiError` responses from `docs/openapi.yaml`.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: const {
        'Accept': 'application/json',
        'X-Tenant-ID': AppConfig.tenantId,
        'X-Platform': AppConfig.platform,
      },
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final session = ref.read(sessionProvider);
        options.headers['X-Tenant-ID'] = AppConfig.tenantId;
        options.headers['X-Platform'] = AppConfig.platform;
        options.headers['X-User-ID'] = session.userId;
        options.headers['X-User-Role'] = session.role.apiValue;
        handler.next(options);
      },
      onError: (err, handler) {
        final apiError = ApiException.fromDio(err);
        handler.reject(
          DioException(
            requestOptions: err.requestOptions,
            response: err.response,
            type: err.type,
            error: apiError,
            message: apiError.message,
          ),
        );
      },
    ),
  );

  return dio;
});
