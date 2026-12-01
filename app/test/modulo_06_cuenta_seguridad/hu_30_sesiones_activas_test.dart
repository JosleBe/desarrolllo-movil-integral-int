import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/auth_exception.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/auth/presentation/sessions_page.dart';

import '../_support/sruu_test_harness.dart';

/// HU-30 · Gestionar sesiones activas (RNF-02).
void main() {
  group('HU-30 Gestionar sesiones activas', () {
    group('Unitarias', () {
      test('lista los dispositivos con fecha y último acceso', () async {
        final auth = freshAuthRepository();
        await auth.login(email: Cuentas.demo.$1, password: Cuentas.demo.$2);
        final sessions = await auth.listSessions();

        expect(sessions, hasLength(1));
        final s = sessions.single;
        expect(s.isCurrent, isTrue);
        expect(s.device, isNotEmpty);
        expect(s.lastAccessAt.isBefore(s.createdAt), isFalse);
      });

      test('cerrar la sesión actual la invalida de inmediato', () async {
        final auth = freshAuthRepository();
        await auth.login(email: Cuentas.demo.$1, password: Cuentas.demo.$2);
        final current = (await auth.listSessions()).single;

        await auth.revokeSession(sessionId: current.id);

        expect(await auth.currentUser(), isNull);
        await expectLater(auth.listSessions(), throwsA(isA<AuthException>()));
      });
    });

    group('Integración', () {
      test('revocar desde la cuenta cierra la sesión de la app', () async {
        final container = appContainer();
        await signIn(container);
        final sessions = await container.read(sessionsProvider.future);

        await container
            .read(accountActionsProvider)
            .revokeSession(sessions.single.id);
        await container.read(authControllerProvider.notifier).refreshSession();

        expect(container.read(authControllerProvider).isAuthenticated, isFalse);
      });

      testWidgets('la pantalla marca la sesión actual', (tester) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: SessionsPage()),
          ),
        );
        await settle(tester);

        expect(find.text('Sesiones activas'), findsOneWidget);
        expect(find.text('Actual'), findsOneWidget);
      });
    });
  });
}
