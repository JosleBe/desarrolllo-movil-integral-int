import 'dart:async';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/app.dart';
import 'package:sruu/core/network/api_client.dart';
import 'package:sruu/core/network/connectivity_providers.dart';
import 'package:sruu/core/network/session_expiry.dart';
import 'package:sruu/core/storage/token_storage.dart';
import 'package:sruu/core/widgets/async_state_views.dart';
import 'package:sruu/core/widgets/skeleton.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';

import '../_support/sruu_test_harness.dart';

/// Adaptador HTTP que responde siempre con [status].
class _StatusAdapter implements HttpClientAdapter {
  _StatusAdapter(this.status);
  final int status;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString('{}', status);

  @override
  void close({bool force = false}) {}
}

DioException _dioError({int? status, DioExceptionType? type}) => DioException(
  requestOptions: RequestOptions(path: '/x'),
  type: type ?? DioExceptionType.badResponse,
  response: status == null
      ? null
      : Response(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: status,
        ),
);

/// HU-50 · Manejo de errores y estados vacíos.
void main() {
  group('HU-50 Manejo de errores y estados vacíos', () {
    group('Unitarias', () {
      test('mensajes claros por tipo de falla', () {
        expect(
          appErrorMessage(_dioError(status: 401)),
          contains('sesión expiró'),
        );
        expect(appErrorMessage(_dioError(status: 503)), contains('servidor'));
        expect(
          appErrorMessage(_dioError(type: DioExceptionType.connectionError)),
          contains('Revisa tu conexión'),
        );
        expect(appErrorMessage(Exception('x')), contains('Intenta de nuevo'));
      });

      test(
        'al volver la conexión se dispara el reintento automático',
        () async {
          final network = StreamController<List<ConnectivityResult>>();
          final container = ProviderContainer(
            overrides: [
              connectivityStreamProvider.overrideWithValue(network.stream),
            ],
          );
          addTearDown(container.dispose);
          container.listen(isOnlineProvider, (_, _) {});

          network.add([ConnectivityResult.none]);
          await Future<void>.delayed(Duration.zero);
          expect(container.read(isOnlineProvider), isFalse);
          expect(container.read(reconnectTickProvider), 0);

          network.add([ConnectivityResult.wifi]);
          await Future<void>.delayed(Duration.zero);
          expect(container.read(isOnlineProvider), isTrue);
          expect(container.read(reconnectTickProvider), 1);
          await network.close();
        },
      );

      test('un 401 del servidor limpia el token y expira la sesión', () async {
        final storage = freshTokenStorage();
        await storage.saveAccessToken('jwt-viejo');
        final container = ProviderContainer(
          overrides: [tokenStorageProvider.overrideWithValue(storage)],
        );
        addTearDown(container.dispose);
        final dio = container.read(dioProvider)
          ..httpClientAdapter = _StatusAdapter(401);

        await expectLater(dio.get<void>('/me'), throwsA(isA<DioException>()));

        expect(await storage.readAccessToken(), isNull);
        expect(container.read(sessionExpiryProvider), 1);
      });
    });

    group('Integración (vistas reutilizables)', () {
      Widget host(AsyncValue<List<int>> value, {VoidCallback? onRetry}) =>
          MaterialApp(
            home: Scaffold(
              body: AsyncContentView<List<int>>(
                value: value,
                onRetry: onRetry,
                isEmpty: (items) => items.isEmpty,
                emptyMessage: 'Aún no tienes rentas',
                builder: (items) => Text('${items.length} elementos'),
              ),
            ),
          );

      testWidgets(
        'carga con skeleton, vacío con mensaje, error con reintento',
        (tester) async {
          await tester.pumpWidget(host(const AsyncLoading()));
          expect(find.byType(SkeletonList), findsOneWidget);

          await tester.pumpWidget(host(const AsyncData([])));
          expect(find.text('Aún no tienes rentas'), findsOneWidget);

          var retried = 0;
          await tester.pumpWidget(
            host(
              AsyncError(
                _dioError(type: DioExceptionType.connectionTimeout),
                StackTrace.empty,
              ),
              onRetry: () => retried++,
            ),
          );
          expect(find.textContaining('Revisa tu conexión'), findsOneWidget);
          await tester.tap(find.text('Reintentar'));
          expect(retried, 1);

          await tester.pumpWidget(host(const AsyncData([1, 2])));
          expect(find.text('2 elementos'), findsOneWidget);
        },
      );
    });

    group('Integración (app completa)', () {
      testWidgets('sin red se muestra el aviso y desaparece al volver', (
        tester,
      ) async {
        final network = StreamController<List<ConnectivityResult>>.broadcast();
        addTearDown(network.close);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              connectivityStreamProvider.overrideWithValue(network.stream),
            ],
            child: const SruuApp(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        network.add([ConnectivityResult.none]);
        await settle(tester);
        expect(
          find.text('Sin conexión. Reintentaremos automáticamente.'),
          findsOneWidget,
        );

        network.add([ConnectivityResult.mobile]);
        await settle(tester);
        expect(
          find.text('Sin conexión. Reintentaremos automáticamente.'),
          findsNothing,
        );
      });

      testWidgets('si la sesión expira se regresa al inicio de sesión', (
        tester,
      ) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester);
        await settle(tester);
        expect(find.text('Catálogo'), findsWidgets);

        final container = ProviderScope.containerOf(
          tester.element(find.byType(SruuApp)),
        );
        container.read(sessionExpiryProvider.notifier).expire();
        await settle(tester);

        expect(container.read(authControllerProvider).isAuthenticated, isFalse);
        expect(
          find.widgetWithText(FilledButton, 'Iniciar sesión'),
          findsOneWidget,
        );
      });
    });
  });
}
