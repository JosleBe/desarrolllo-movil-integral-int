import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/auth_exception.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';

import '../_support/sruu_test_harness.dart';

/// HU-03 · Inicio y cierre de sesión seguro (RF-03, RNF-02).
void main() {
  group('HU-03 Inicio y cierre de sesión seguro', () {
    group('Unitarias', () {
      test(
        'credenciales correctas emiten y guardan el token de sesión',
        () async {
          final storage = freshTokenStorage();
          final auth = freshAuthRepository();
          final user = await auth.login(
            email: Cuentas.demo.$1,
            password: Cuentas.demo.$2,
          );

          expect(user.email, Cuentas.demo.$1);
          expect(await storage.readAccessToken(), isNotNull);
          expect(await auth.currentUser(), isNotNull);
        },
      );

      test(
        'el error es genérico: no revela si falló el correo o la clave',
        () async {
          final auth = freshAuthRepository();
          Object? wrongPassword;
          Object? unknownEmail;
          try {
            await auth.login(email: Cuentas.demo.$1, password: 'incorrecta');
          } catch (e) {
            wrongPassword = e;
          }
          try {
            await auth.login(email: 'nadie@utez.edu.mx', password: 'x');
          } catch (e) {
            unknownEmail = e;
          }

          expect(wrongPassword, isA<InvalidCredentials>());
          expect(unknownEmail, isA<InvalidCredentials>());
          expect(
            (wrongPassword! as AuthException).message,
            (unknownEmail! as AuthException).message,
          );
        },
      );

      test(
        'cerrar sesión invalida el token y los endpoints privados',
        () async {
          final storage = freshTokenStorage();
          final auth = freshAuthRepository();
          await auth.login(email: Cuentas.demo.$1, password: Cuentas.demo.$2);

          await auth.logout();

          expect(await storage.readAccessToken(), isNull);
          expect(await auth.currentUser(), isNull);
          await expectLater(auth.listSessions(), throwsA(isA<AuthException>()));
          await expectLater(
            auth.updateProfile(fullName: 'X'),
            throwsA(isA<AuthException>()),
          );
        },
      );
    });

    group('Integración', () {
      test('el controlador refleja login, error y logout', () async {
        final container = appContainer();
        await settleSession(container);
        final controller = container.read(authControllerProvider.notifier);

        expect(
          await controller.login(email: Cuentas.demo.$1, password: 'mala'),
          isFalse,
        );
        expect(
          container.read(authControllerProvider).errorMessage,
          'Correo o contraseña incorrectos',
        );

        await signIn(container);
        expect(container.read(authControllerProvider).isAuthenticated, isTrue);
        expect(container.read(authControllerProvider).errorMessage, isNull);

        await controller.logout();
        expect(container.read(authControllerProvider).isAuthenticated, isFalse);
      });

      testWidgets('login con la UI entra al catálogo y logout regresa', (
        tester,
      ) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester);
        expect(find.text('Catálogo'), findsWidgets);

        final logout = find.byTooltip('Cerrar sesión');
        expect(logout, findsOneWidget);
        await tester.tap(logout);
        await settle(tester);

        expect(
          find.widgetWithText(FilledButton, 'Iniciar sesión'),
          findsOneWidget,
        );
      });

      testWidgets('credenciales incorrectas muestran el error genérico', (
        tester,
      ) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester, (Cuentas.demo.$1, 'equivocada'));
        await settle(tester);

        expect(find.text('Correo o contraseña incorrectos'), findsOneWidget);
        expect(find.text('Catálogo'), findsNothing);
      });
    });
  });
}
