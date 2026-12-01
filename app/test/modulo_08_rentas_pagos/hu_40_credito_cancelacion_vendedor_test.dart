import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/domain/admin_repositories.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/reception/domain/qr_validation.dart';
import 'package:sruu/features/reception/presentation/providers/reception_providers.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/credit_balance.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-40 · Crédito a favor por cancelación del Vendedor.
void main() {
  group('HU-40 Crédito a favor por cancelación del Vendedor', () {
    group('Unitarias', () {
      test(
        'acredita lo pagado, registra el movimiento e invalida el QR',
        () async {
          final repo = MockRentalRepository();
          final r = await confirmedRental(repo, renterId: 'u-c');

          final cancelled = await repo.cancelBySeller(
            rentalId: r.id,
            creditAmount: r.payment!.amountPaid,
            reason: 'Se descompuso',
          );
          final balance = await repo.getCreditBalance('u-c');

          expect(cancelled.status, RentalStatus.cancelled);
          expect(cancelled.isQrInvalidated, isTrue);
          expect(balance.balance, r.amount);
          expect(balance.movements.single.isCredit, isTrue);
          expect(balance.movements.single.rentalId, r.id);
        },
      );

      test('solo antes de la entrega', () async {
        final repo = MockRentalRepository();
        // r-0 ya está EN RENTA.
        await expectLater(
          repo.cancelBySeller(rentalId: 'r-0', creditAmount: 75),
          throwsA(isA<InvalidRentalTransition>()),
        );
      });

      test('no aplica a solicitudes sin pagar', () async {
        final repo = MockRentalRepository();
        final r = await repo.request(
          renterId: 'u-c',
          renterName: 'C',
          request: rentalRequest('l-np'),
        );
        await expectLater(
          repo.cancelBySeller(rentalId: r.id, creditAmount: 10),
          throwsA(isA<InvalidRentalTransition>()),
        );
      });

      test(
        'el saldo se aplica como descuento y no puede exceder lo disponible',
        () async {
          final repo = MockRentalRepository();
          final first = await confirmedRental(
            repo,
            renterId: 'u-c',
            listingId: 'l-1x',
          );
          await repo.cancelBySeller(rentalId: first.id, creditAmount: 30);

          final next = await repo.request(
            renterId: 'u-c',
            renterName: 'C',
            request: rentalRequest('l-2x'),
          );
          await repo.approve(rentalId: next.id);
          await expectLater(
            repo.pay(rentalId: next.id, useCredit: 31),
            throwsA(isA<InsufficientCredit>()),
          );
          final paid = await repo.pay(rentalId: next.id, useCredit: 30);

          expect(paid.payment!.creditApplied, 30);
          expect(paid.payment!.amountPaid, paid.amount - 30);
          final balance = await repo.getCreditBalance('u-c');
          expect(balance.balance, 0);
          expect(balance.movements.last.isDebit, isTrue);
        },
      );
    });

    group('Integración', () {
      test(
        'cancelación del Vendedor: saldo, QR rechazado y bitácora',
        () async {
          final container = appContainer();
          await approveAs(container, Cuentas.laura, 'r-2');
          await switchTo(container, Cuentas.demo);
          final paid = await container.read(rentalActionsProvider).pay('r-2');
          final demoId = paid.renterId;

          await switchTo(container, Cuentas.laura);
          await container
              .read(rentalActionsProvider)
              .cancelBySeller('r-2', paid.payment!.amountPaid, reason: 'Roto');

          final balance = await container.read(
            creditBalanceProvider(demoId).future,
          );
          expect(balance.balance, paid.amount);
          final qr = await container
              .read(receptionActionsProvider)
              .validateAny(paid.ticket!.payload);
          expect((qr as QrRejected).reason, QrRejectionReason.alreadyUsed);
          final audit = await container
              .read(auditRepositoryProvider)
              .query(const AuditFilters(action: AuditAction.creditMovement));
          expect(audit.first.subjectId, demoId);
          expect(audit.first.newState, startsWith('+'));
        },
      );

      test('otro Vendedor no puede cancelar una renta ajena', () async {
        final container = appContainer();
        await signIn(container, Cuentas.pedro);
        await expectLater(
          container.read(rentalActionsProvider).cancelBySeller('r-3', 40),
          throwsA(isA<RentalNotAllowed>()),
        );
      });
    });
  });
}
