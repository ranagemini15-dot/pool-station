import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../state/session_provider.dart';
import 'api_error.dart';

/// Shared Dio HTTP client strictly using Bearer JWT with single-flight auto-refresh via /auth/refresh
/// and clean redirect to /login when the refresh token expires or is revoked.
final dioProvider = Provider<Dio>((ref) {
  final baseOptions = BaseOptions(
    baseUrl: AppConfig.apiBaseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 15),
    headers: const {
      'Accept': 'application/json',
      'X-Tenant-ID': AppConfig.tenantId,
      'X-Platform': AppConfig.platform,
    },
  );
  final dio = Dio(baseOptions);
  Future<bool>? refreshInFlight;

  Future<bool> performRefresh() async {
    final rt = ref.read(sessionProvider).refreshToken?.trim();
    if (rt == null || rt.isEmpty) return false;
    try {
      final refreshDio = Dio(baseOptions);
      final resp = await refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: <String, dynamic>{'refresh_token': rt},
      );
      final data = resp.data?['data'] as Map<String, dynamic>?;
      final newAT = (data?['access_token'] as String?)?.trim() ?? '';
      final newRT = (data?['refresh_token'] as String?)?.trim() ?? '';
      if (newAT.isEmpty || newRT.isEmpty) return false;
      await ref
          .read(sessionProvider.notifier)
          .updateTokens(accessToken: newAT, refreshToken: newRT);
      return true;
    } catch (_) {
      return false;
    }
  }

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final session = ref.read(sessionProvider);
        options.headers['X-Tenant-ID'] = AppConfig.tenantId;
        options.headers['X-Platform'] = AppConfig.platform;

        final token = session.accessToken?.trim();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
          options.headers.remove('X-User-ID');
          options.headers.remove('X-User-Role');
        } else {
          options.headers.remove('Authorization');
          options.headers.remove('X-User-ID');
          options.headers.remove('X-User-Role');
        }
        handler.next(options);
      },
      onError: (err, handler) async {
        final status = err.response?.statusCode;
        final path = err.requestOptions.path;
        final alreadyRetried = err.requestOptions.extra['_retried_auth'] == true;
        final isAuthPath = path.startsWith('/auth/login') ||
            path.startsWith('/auth/refresh') ||
            path.startsWith('/auth/logout');
        final hasToken =
            (ref.read(sessionProvider).accessToken?.trim() ?? '').isNotEmpty;

        if (status == 401 && !alreadyRetried && !isAuthPath && hasToken) {
          refreshInFlight ??= performRefresh().whenComplete(() {
            refreshInFlight = null;
          });
          final refreshed = await refreshInFlight!;
          if (refreshed) {
            try {
              final nextToken = ref.read(sessionProvider).accessToken ?? '';
              final retryOpts = err.requestOptions;
              retryOpts.extra['_retried_auth'] = true;
              retryOpts.headers['Authorization'] = 'Bearer $nextToken';
              final retried = await dio.fetch<dynamic>(retryOpts);
              handler.resolve(retried);
              return;
            } catch (retryErr) {
              if (retryErr is DioException) {
                final apiErr = ApiException.fromDio(retryErr);
                handler.reject(
                  DioException(
                    requestOptions: retryErr.requestOptions,
                    response: retryErr.response,
                    type: retryErr.type,
                    error: apiErr,
                    message: apiErr.message,
                  ),
                );
                return;
              }
            }
          } else {
            await ref.read(sessionProvider.notifier).logout();
          }
        }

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
