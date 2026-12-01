import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/auth_exception.dart';
import 'package:sruu/features/auth/domain/password_strength.dart';
import 'package:sruu/features/auth/presentation/change_password_page.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-29 · Cambiar contraseña desde el perfil (RNF-02).
void main() {
  group('HU-29 Cambiar contraseña desde el perfil', () {
    group('Unitarias', () {
      test('las reglas coinciden con el backend (8 a 72 caracteres)', () {
        expect(PasswordRules.validate('1234567'), isNotNull);
        expect(PasswordRules.validate('12345678'), isNull);
        expect(PasswordRules.validate('a' * 72), isNull);
        expect(PasswordRules.validate('a' * 73), isNotNull);
      });

      test('el indicador de fuerza crece con la variedad de caracteres', () {
        expect(PasswordStrength.of('abc'), PasswordStrength.invalid);
        expect(PasswordStrength.of('abcdefgh'), PasswordStrength.weak);
        expect(PasswordStrength.of('abcdef12'), PasswordStrength.medium);
        expect(PasswordStrength.of('Abcdef12!x'), PasswordStrength.strong);
      });

      test('exige la contraseña actual', () async {
        final auth = freshAuthRepository();
        await auth.login(email: Cuentas.demo.$1, password: Cuentas.demo.$2);
        await expectLater(
          auth.changePassword(
            currentPassword: 'equivocada',
            newPassword: 'nueva-clave-1',
          ),
          throwsA(isA<IncorrectPassword>()),
        );
      });

      test('rechaza una nueva contraseña que no cumple las reglas', () async {
        final auth = freshAuthRepository();
        await auth.login(email: Cuentas.demo.$1, password: Cuentas.demo.$2);
        await expectLater(
          auth.changePassword(
            currentPassword: Cuentas.demo.$2,
            newPassword: 'corta',
          ),
          throwsA(isA<InvalidAuthData>()),
        );
      });

      test('cambia la clave y genera el aviso de notificación', () async {
        final auth = freshAuthRepository();
        await auth.login(email: Cuentas.demo.$1, password: Cuentas.demo.$2);
        await auth.changePassword(
          currentPassword: Cuentas.demo.$2,
          newPassword: 'nueva-clave-1',
        );
        final notices = await auth.listNotifications();
        expect(notices.any((n) => n.title == 'Contraseña actualizada'), isTrue);
        await auth.logout();
        await auth.login(email: Cuentas.demo.$1, password: 'nueva-clave-1');
      });
    });

    group('Integración', () {
      test('el aviso aparece en el centro de notificaciones', () async {
        final container = appContainer();
        await signIn(container);
        await container
            .read(accountActionsProvider)
            .changePassword(
              currentPassword: Cuentas.demo.$2,
              newPassword: 'nueva-clave-1',
            );
        container.invalidate(notificationsProvider);
        final notices = await container.read(notificationsProvider.future);
        expect(notices.any((n) => n.title == 'Contraseña actualizada'), isTrue);
      });

      testWidgets('el formulario muestra la fuerza mientras se escribe', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: ChangePasswordPage()),
          ),
        );
        await tester.pump();

        final field = find.widgetWithText(TextFormField, 'Nueva contraseña');
        await tester.enterText(field, 'abcdefgh');
        await tester.pump();
        expect(find.text('Débil'), findsOneWidget);
        await tester.enterText(field, 'Abcdef12!x');
        await tester.pump();
        expect(find.text('Fuerte'), findsOneWidget);

        await tester.tap(find.text('Actualizar contraseña'));
        await tester.pump();
        expect(find.text('Ingresa tu contraseña actual'), findsOneWidget);
        expect(find.text('Las contraseñas no coinciden'), findsOneWidget);
      });
    });
  });
}
