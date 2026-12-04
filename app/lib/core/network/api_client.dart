import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import '../config/logger_seguro.dart';
import '../storage/token_storage.dart';
import 'session_expiry.dart';

/// Cliente HTTP compartido. Adjunta el JWT a cada petición y limpia la
/// sesión cuando el backend responde 401.
final dioProvider = Provider<Dio>((ref) {
  final tokenStorage = ref.watch(tokenStorageProvider);
  final sessionExpiry = ref.watch(sessionExpiryProvider.notifier);

  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Accept': 'application/json'},
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await tokenStorage.readAccessToken();
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) async {
        if (error.response?.statusCode == 401) {
          await tokenStorage.clear();
          sessionExpiry.expire();
        }
        handler.next(error);
      },
    ),
  );

  if (LoggerSeguro.habilitado) {
    dio.interceptors.add(
      LogInterceptor(
        requestBody: true,
        responseBody: true,
        logPrint: (log) => LoggerSeguro.debug(log.toString(), tag: 'HTTP'),
      ),
    );
  }

  return dio;
});
