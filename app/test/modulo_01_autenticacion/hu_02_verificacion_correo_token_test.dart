import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/auth_exception.dart';
import 'package:sruu/features/auth/domain/user.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';

import '../_support/sruu_test_harness.dart';

/// HU-02 · Verificación del correo por token (RF-02, RN-01).
void main() {
  group('HU-02 Verificación del correo por token', () {
    group('Unitarias', () {
      test('el registro genera un token de verificación', () async {
        final auth = freshAuthRepository();
        final result = await auth.register(
          fullName: 'Ana',
          email: 'ana@utez.edu.mx',
          password: 'password1',
        );
        expect(result.devToken, matches(RegExp(r'^\d{6}$')));
      });

      test('un token válido verifica la cuenta como Usuario Base', () async {
        final auth = freshAuthRepository();
        final result = await auth.register(
          fullName: 'Ana',
          email: 'ana@utez.edu.mx',
          password: 'password1',
        );
        final user = await auth.verifyEmail(
          email: 'ana@utez.edu.mx',
          token: result.devToken,
        );
        expect(user.status, AccountStatus.verified);
        expect(user.isVerified, isTrue);
      });

      test('un token incorrecto se rechaza', () async {
        final auth = freshAuthRepository();
        await auth.register(
          fullName: 'Ana',
          email: 'ana@utez.edu.mx',
          password: 'password1',
        );
        await expectLater(
          auth.verifyEmail(email: 'ana@utez.edu.mx', token: '000000'),
          throwsA(isA<InvalidVerificationToken>()),
        );
      });

      test('un token ya usado no vuelve a servir', () async {
        final auth = freshAuthRepository();
        final result = await auth.register(
          fullName: 'Ana',
          email: 'ana@utez.edu.mx',
          password: 'password1',
        );
        await auth.verifyEmail(
          email: 'ana@utez.edu.mx',
          token: result.devToken,
        );
        await expectLater(
          auth.verifyEmail(email: 'ana@utez.edu.mx', token: result.devToken),
          throwsA(isA<InvalidVerificationToken>()),
        );
      });

      test('reenviar emite un token nuevo que sí verifica la cuenta', () async {
        final auth = freshAuthRepository();
        await auth.register(
          fullName: 'Ana',
          email: 'ana@utez.edu.mx',
          password: 'password1',
        );
        final fresh = await auth.resendVerificationToken(
          email: 'ana@utez.edu.mx',
        );
        final user = await auth.verifyEmail(
          email: 'ana@utez.edu.mx',
          token: fresh,
        );
        expect(user.isVerified, isTrue);
      });

      test('una cuenta sin verificar no puede iniciar sesión', () async {
        final auth = freshAuthRepository();
        await auth.register(
          fullName: 'Ana',
          email: 'ana@utez.edu.mx',
          password: 'password1',
        );
        await expectLater(
          auth.login(email: 'ana@utez.edu.mx', password: 'password1'),
          throwsA(isA<AccountNotVerified>()),
        );
      });
    });

    group('Integración', () {
      test('verificar con el controlador no abre sesión por sí solo', () async {
        final auth = freshAuthRepository();
        final container = appContainer(auth: auth);
        await settleSession(container);
        final result = await auth.register(
          fullName: 'Ana',
          email: 'ana@utez.edu.mx',
          password: 'password1',
        );

        final ok = await container
            .read(authControllerProvider.notifier)
            .verifyEmail(email: 'ana@utez.edu.mx', token: result.devToken);

        expect(ok, isTrue);
        expect(container.read(authControllerProvider).isAuthenticated, isFalse);
        final user = await signIn(container, ('ana@utez.edu.mx', 'password1'));
        expect(user.isVerified, isTrue);
      });

      test('el controlador expone el error de un token vencido', () async {
        final auth = freshAuthRepository();
        final container = appContainer(auth: auth);
        await settleSession(container);
        await auth.register(
          fullName: 'Ana',
          email: 'ana@utez.edu.mx',
          password: 'password1',
        );

        final ok = await container
            .read(authControllerProvider.notifier)
            .verifyEmail(email: 'ana@utez.edu.mx', token: '999999');

        expect(ok, isFalse);
        expect(
          container.read(authControllerProvider).errorMessage,
          const InvalidVerificationToken().message,
        );
      });

      testWidgets('registro → verificación → inicio de sesión desde la UI', (
        tester,
      ) async {
        await pumpSruuApp(tester);
        await tester.tap(find.text('Crear una cuenta'));
        await settle(tester);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nombre completo'),
          'Ana López',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Correo institucional'),
          'ana.lopez@utez.edu.mx',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Contraseña'),
          'password1',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Confirmar contraseña'),
          'password1',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Registrarme'));
        await settle(tester);

        // En desarrollo el código llega precargado; también se ofrece
        // reenviarlo si venció.
        expect(find.text('Reenviar código'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Verificar'));
        await settle(tester);

        // Tras verificar regresa al login y la cuenta ya puede entrar.
        expect(
          find.widgetWithText(FilledButton, 'Iniciar sesión'),
          findsOneWidget,
        );
        await loginThroughUi(tester, ('ana.lopez@utez.edu.mx', 'password1'));
        await settle(tester);
        expect(find.text('Hola, Ana'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  });
}
