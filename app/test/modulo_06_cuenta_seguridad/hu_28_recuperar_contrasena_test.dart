import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/data/mock_auth_repository.dart';
import 'package:sruu/features/auth/domain/auth_exception.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-28 · Recuperar contraseña (RNF-02).
void main() {
  group('HU-28 Recuperar contraseña', () {
    group('Unitarias', () {
      test('el token restablece la contraseña y es de un solo uso', () async {
        final auth = freshAuthRepository();
        final token = await auth.requestPasswordReset(email: Cuentas.demo.$1);

        await auth.resetPassword(
          email: Cuentas.demo.$1,
          token: token,
          newPassword: 'nueva-clave-1',
        );
        await expectLater(
          auth.resetPassword(
            email: Cuentas.demo.$1,
            token: token,
            newPassword: 'otra-clave-2',
          ),
          throwsA(isA<InvalidResetToken>()),
        );
        final user = await auth.login(
          email: Cuentas.demo.$1,
          password: 'nueva-clave-1',
        );
        expect(user.email, Cuentas.demo.$1);
      });

      test('el token vence a los 15 minutos', () async {
        var now = DateTime(2026, 5, 1, 10);
        final auth = MockAuthRepository(freshTokenStorage(), clock: () => now);
        final token = await auth.requestPasswordReset(email: Cuentas.demo.$1);

        now = now.add(
          MockAuthRepository.resetTokenTtl + const Duration(seconds: 1),
        );

        await expectLater(
          auth.resetPassword(
            email: Cuentas.demo.$1,
            token: token,
            newPassword: 'nueva-clave-1',
          ),
          throwsA(isA<InvalidResetToken>()),
        );
      });

      test('dentro de la vigencia el token sí funciona', () async {
        var now = DateTime(2026, 5, 1, 10);
        final auth = MockAuthRepository(freshTokenStorage(), clock: () => now);
        final token = await auth.requestPasswordReset(email: Cuentas.demo.$1);
        now = now.add(const Duration(minutes: 14));
        await auth.resetPassword(
          email: Cuentas.demo.$1,
          token: token,
          newPassword: 'nueva-clave-1',
        );
      });

      test('responde igual aunque el correo no exista', () async {
        final auth = freshAuthRepository();
        final result = await auth.requestPasswordReset(
          email: 'nadie@utez.edu.mx',
        );
        expect(result, isEmpty, reason: 'sin error ni pista de existencia');
      });

      test('la nueva contraseña debe cumplir las reglas', () async {
        final auth = freshAuthRepository();
        final token = await auth.requestPasswordReset(email: Cuentas.demo.$1);
        await expectLater(
          auth.resetPassword(
            email: Cuentas.demo.$1,
            token: token,
            newPassword: 'corta',
          ),
          throwsA(isA<InvalidAuthData>()),
        );
      });
    });

    group('Integración', () {
      test('restablecer cierra las sesiones abiertas', () async {
        final container = appContainer();
        await signIn(container);
        final actions = container.read(accountActionsProvider);
        final token = await actions.requestPasswordReset(Cuentas.demo.$1);

        await actions.resetPassword(
          email: Cuentas.demo.$1,
          token: token,
          newPassword: 'nueva-clave-1',
        );

        await expectLater(
          container.read(accountRepositoryProvider).listSessions(),
          throwsA(isA<AuthException>()),
        );
      });

      testWidgets(
        '"¿Olvidaste tu contraseña?" envía el código y cambia la clave',
        (tester) async {
          await pumpSruuApp(tester);
          await tester.tap(find.text('¿Olvidaste tu contraseña?'));
          await settle(tester);
          expect(find.text('Recuperar contraseña'), findsOneWidget);

          await tester.enterText(
            find.widgetWithText(TextFormField, 'Correo institucional'),
            Cuentas.demo.$1,
          );
          await tester.tap(find.widgetWithText(FilledButton, 'Enviar código'));
          await settle(tester);
          expect(find.text('Código recibido'), findsOneWidget);

          await tester.enterText(
            find.widgetWithText(TextFormField, 'Nueva contraseña'),
            'nueva-clave-1',
          );
          await tester.tap(
            find.widgetWithText(FilledButton, 'Cambiar contraseña'),
          );
          await settle(tester);

          await loginThroughUi(tester, (Cuentas.demo.$1, 'nueva-clave-1'));
          await settle(tester);
          expect(find.text('Hola, Usuario'), findsOneWidget);
        },
      );
    });
  });
}
