import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/auth_exception.dart';
import 'package:sruu/features/auth/domain/user.dart';

import '../_support/sruu_test_harness.dart';

/// HU-01 · Registro con correo institucional (RF-01, RN-01, RNF-01).
void main() {
  group('HU-01 Registro con correo institucional', () {
    group('Unitarias', () {
      test(
        'rechaza un dominio distinto a @utez.edu.mx con mensaje claro',
        () async {
          final auth = freshAuthRepository();
          await expectLater(
            auth.register(
              fullName: 'Ana',
              email: 'ana@gmail.com',
              password: 'password1',
            ),
            throwsA(
              isA<InvalidInstitutionalEmail>().having(
                (e) => e.message,
                'mensaje',
                contains('@utez.edu.mx'),
              ),
            ),
          );
        },
      );

      test(
        'rechaza subdominios que solo imitan el dominio institucional',
        () async {
          final auth = freshAuthRepository();
          await expectLater(
            auth.register(
              fullName: 'Ana',
              email: 'ana@utez.edu.mx.evil.com',
              password: 'password1',
            ),
            throwsA(isA<InvalidInstitutionalEmail>()),
          );
        },
      );

      test('crea la cuenta en estado pendiente de verificación', () async {
        final auth = freshAuthRepository();
        final result = await auth.register(
          fullName: '  Ana López ',
          email: 'ANA@UTEZ.EDU.MX',
          password: 'password1',
        );

        expect(result.user.status, AccountStatus.pendingVerification);
        expect(result.user.isVerified, isFalse);
        expect(result.user.email, 'ana@utez.edu.mx', reason: 'se normaliza');
        expect(result.user.fullName, 'Ana López');
      });

      test('el correo es único: un segundo registro se rechaza', () async {
        final auth = freshAuthRepository();
        await auth.register(
          fullName: 'Ana',
          email: 'ana@utez.edu.mx',
          password: 'password1',
        );
        await expectLater(
          auth.register(
            fullName: 'Ana 2',
            email: 'Ana@utez.edu.mx',
            password: 'password2',
          ),
          throwsA(isA<EmailAlreadyRegistered>()),
        );
      });

      test(
        'la cuenta nueva nace sin permisos de Rentador ni Vendedor',
        () async {
          final auth = freshAuthRepository();
          final result = await auth.register(
            fullName: 'Ana',
            email: 'ana@utez.edu.mx',
            password: 'password1',
          );
          expect(result.user.permissions.isRestricted, isTrue);
          expect(result.user.permissions.admin, isFalse);
        },
      );

      test('el modelo de dominio nunca expone la contraseña', () async {
        final auth = freshAuthRepository();
        final result = await auth.register(
          fullName: 'Ana',
          email: 'ana@utez.edu.mx',
          password: 'password-secreta',
        );
        expect(result.user.toString(), isNot(contains('password-secreta')));
      });
    });

    group('Integración (pantalla de registro)', () {
      testWidgets('el formulario rechaza un correo no institucional', (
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
          'ana@gmail.com',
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

        expect(find.text('Usa tu correo @utez.edu.mx'), findsOneWidget);
        expect(find.text('Verifica tu correo'), findsNothing);
      });

      testWidgets('un registro válido lleva a la verificación del correo', (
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

        expect(find.text('Verifica tu correo'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  });
}
