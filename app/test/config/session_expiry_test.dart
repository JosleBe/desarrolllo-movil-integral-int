import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/core/network/api_client.dart';
import 'package:sruu/core/network/session_expiry.dart';
import 'package:sruu/core/storage/token_storage.dart';
import 'package:sruu/features/auth/data/mock_auth_repository.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';

void main() {
  test('HU-50 un 401 limpia el token y avisa la expiración', () async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    final storage = TokenStorage(const FlutterSecureStorage());
    await storage.saveAccessToken('token-viejo');

    final container = ProviderContainer(
      overrides: [tokenStorageProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);

    final dio = container.read(dioProvider);
    dio.httpClientAdapter = _UnauthorizedAdapter();

    await expectLater(
      dio.get<void>('/privado'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          401,
        ),
      ),
    );

    expect(await storage.readAccessToken(), isNull);
    expect(container.read(sessionExpiryProvider), 1);
  });

  test('HU-50 la expiración cierra la sesión local', () async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    final auth = MockAuthRepository(TokenStorage(const FlutterSecureStorage()));
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(auth)],
    );
    addTearDown(container.dispose);

    await container
        .read(authControllerProvider.notifier)
        .login(email: 'demo@utez.edu.mx', password: 'demo1234');
    expect(container.read(authControllerProvider).user, isNotNull);

    container.read(sessionExpiryProvider.notifier).expire();

    expect(container.read(authControllerProvider).user, isNull);
    expect(container.read(authControllerProvider).isAuthenticated, isFalse);
  });
}

class _UnauthorizedAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      '{}',
      401,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
