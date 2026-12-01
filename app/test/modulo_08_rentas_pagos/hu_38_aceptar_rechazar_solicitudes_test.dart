import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/account.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-38 · Rechazar o aceptar solicitudes de renta.
void main() {
  group('HU-38 Aceptar o rechazar solicitudes', () {
    group('Unitarias', () {
      test('aprobar habilita el pago', () async {
        final repo = MockRentalRepository();
        final r = await repo.request(
          renterId: 'u-r',
          renterName: 'R',
          request: rentalRequest('l-a'),
        );
        expect(r.canPay, isFalse);
        final approved = await repo.approve(rentalId: r.id);
        expect(approved.status, RentalStatus.approved);
        expect(approved.canPay, isTrue);
      });

      test('rechazar guarda el motivo opcional', () async {
        final repo = MockRentalRepository();
        final a = await repo.request(
          renterId: 'u-r',
          renterName: 'R',
          request: rentalRequest('l-a'),
        );
        final b = await repo.request(
          renterId: 'u-r',
          renterName: 'R',
          request: rentalRequest('l-b'),
        );
        final withReason = await repo.reject(
          rentalId: a.id,
          reason: 'En mantenimiento',
        );
        final withoutReason = await repo.reject(rentalId: b.id);

        expect(withReason.status, RentalStatus.rejected);
        expect(withReason.rejectionReason, 'En mantenimiento');
        expect(withoutReason.rejectionReason, isNull);
        await expectLater(
          repo.pay(rentalId: a.id),
          throwsA(isA<InvalidRentalTransition>()),
        );
      });

      test('no se responde dos veces la misma solicitud', () async {
        final repo = MockRentalRepository();
        final r = await repo.request(
          renterId: 'u-r',
          renterName: 'R',
          request: rentalRequest('l-a'),
        );
        await repo.approve(rentalId: r.id);
        await expectLater(
          repo.reject(rentalId: r.id),
          throwsA(isA<InvalidRentalTransition>()),
        );
      });
    });

    group('Integración', () {
      test('solo el Vendedor del artículo puede responder', () async {
        final container = appContainer();
        await signIn(container, Cuentas.pedro);
        // r-2 es una solicitud sobre un artículo de Laura.
        await expectLater(
          container.read(rentalActionsProvider).approve('r-2'),
          throwsA(isA<RentalNotAllowed>()),
        );
        await expectLater(
          container.read(rentalActionsProvider).reject('r-2'),
          throwsA(isA<RentalNotAllowed>()),
        );
      });

      test('el Rentador ve la aprobación y recibe el aviso', () async {
        final container = appContainer();
        await approveAs(container, Cuentas.laura, 'r-2');
        await switchTo(container, Cuentas.demo);

        final mine = await container.read(myRentalsProvider.future);
        expect(
          mine.firstWhere((r) => r.id == 'r-2').status,
          RentalStatus.approved,
        );
        final notices = await container.read(notificationsProvider.future);
        final notice = notices.firstWhere(
          (n) => n.type == NotificationType.approved,
        );
        expect(notice.rentalId, 'r-2');
      });

      test('el Rentador ve el rechazo con su motivo', () async {
        final container = appContainer();
        await signIn(container, Cuentas.laura);
        await container
            .read(rentalActionsProvider)
            .reject('r-2', reason: 'Ya no está disponible');
        await switchTo(container, Cuentas.demo);

        final rental = await container.read(rentalDetailProvider('r-2').future);
        expect(rental!.status, RentalStatus.rejected);
        expect(rental.rejectionReason, 'Ya no está disponible');
        final notices = await container.read(notificationsProvider.future);
        expect(
          notices.any(
            (n) =>
                n.type == NotificationType.rejected &&
                n.message.contains('Ya no está disponible'),
          ),
          isTrue,
        );
      });
    });
  });
}
