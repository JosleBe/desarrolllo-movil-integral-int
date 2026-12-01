import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/auth_exception.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';

import '../_support/sruu_test_harness.dart';

/// HU-31 · Eliminar mi cuenta.
void main() {
  group('HU-31 Eliminar mi cuenta', () {
    group('Unitarias', () {
      test('requiere confirmar con la contraseña', () async {
        final auth = freshAuthRepository();
        await auth.login(email: Cuentas.pedro.$1, password: Cuentas.pedro.$2);
        await expectLater(
          auth.deleteAccount(password: 'incorrecta'),
          throwsA(isA<IncorrectPassword>()),
        );
      });

      test('bloquea con rentas activas o incidencias abiertas', () async {
        final auth = freshAuthRepository();
        auth.setDeletionBlockers(Cuentas.pedro.$1, incidences: true);
        await auth.login(email: Cuentas.pedro.$1, password: Cuentas.pedro.$2);
        await expectLater(
          auth.deleteAccount(password: Cuentas.pedro.$2),
          throwsA(isA<AccountDeletionBlocked>()),
        );
      });

      test('anonimiza los datos y ya no se puede entrar', () async {
        final auth = freshAuthRepository();
        await auth.login(email: Cuentas.pedro.$1, password: Cuentas.pedro.$2);
        await auth.deleteAccount(password: Cuentas.pedro.$2);

        final users = await auth.listUsers();
        final pedro = users.firstWhere((u) => u.email == Cuentas.pedro.$1);
        expect(pedro.fullName, 'Usuario eliminado');
        await expectLater(
          auth.login(email: Cuentas.pedro.$1, password: Cuentas.pedro.$2),
          throwsA(isA<AccountDeleted>()),
        );
      });
    });

    group('Integración', () {
      test('con rentas activas en la app la baja se bloquea', () async {
        // Usuario Demo tiene rentas en curso como Rentador y Vendedor.
        final container = appContainer();
        await signIn(container);
        await expectLater(
          container.read(accountActionsProvider).deleteAccount(Cuentas.demo.$2),
          throwsA(isA<AccountDeletionBlocked>()),
        );
        expect(container.read(authControllerProvider).isAuthenticated, isTrue);
      });

      test('una solicitud abierta también bloquea la baja', () async {
        final container = appContainer();
        await signIn(container, Cuentas.laura);
        await container
            .read(rentalActionsProvider)
            .request(
              rentalRequest(
                'l-3',
                ownerId: 'u-pedro',
                startIn: const Duration(days: 30),
              ),
            );
        await expectLater(
          container
              .read(accountActionsProvider)
              .deleteAccount(Cuentas.laura.$2),
          throwsA(isA<AccountDeletionBlocked>()),
        );
      });

      test('sin pendientes la baja cierra la sesión', () async {
        final auth = freshAuthRepository();
        final cuenta = await registerVerified(
          auth,
          email: 'baja@utez.edu.mx',
          renter: true,
          seller: true,
        );
        final container = appContainer(auth: auth);
        await signIn(container, cuenta);

        await container.read(accountActionsProvider).deleteAccount(cuenta.$2);

        expect(container.read(authControllerProvider).isAuthenticated, isFalse);
      });
    });
  });
}
