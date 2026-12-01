import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/reception/data/qr_validator.dart';
import 'package:sruu/features/reception/domain/qr_validation.dart';
import 'package:sruu/features/reception/presentation/providers/reception_providers.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/qr_ticket.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';

import '../_support/sruu_test_harness.dart';

/// HU-17 · Vigencia y un solo uso del QR (RNF-05, RN-06).
void main() {
  group('HU-17 Vigencia y un solo uso del QR', () {
    group('Unitarias', () {
      final now = DateTime(2026, 6, 1, 12);
      QrTicket ticket({
        bool used = false,
        Duration ttl = const Duration(hours: 1),
      }) {
        return QrTicket(
          token: 't',
          signature: 's',
          phase: QrPhase.pickup,
          issuedAt: now,
          expiresAt: now.add(ttl),
          used: used,
        );
      }

      test('vigente antes de vencer y sin usar', () {
        expect(ticket().stateAt(now), QrState.valid);
      });

      test('vence automáticamente al pasar su vigencia', () {
        expect(
          ticket().stateAt(now.add(const Duration(hours: 2))),
          QrState.expired,
        );
      });

      test('usado tiene prioridad sobre vencido', () {
        expect(
          ticket(used: true).stateAt(now.add(const Duration(days: 9))),
          QrState.used,
        );
      });
    });

    group('Integración', () {
      test('tras procesar la entrega, el QR se rechaza como usado', () async {
        final repo = MockRentalRepository();
        final validator = QrValidator(repo);
        final rental = await confirmedRental(repo);
        final payload = rental.ticket!.payload;

        await repo.receiveFromSeller(
          rentalId: rental.id,
          itemCondition: 'Bien',
          receivedBy: 'Recepción',
        );
        await repo.deliverToRenter(
          rentalId: rental.id,
          scannedToken: rental.ticket!.token,
        );

        final second = await validator.validateForPickup(payload);
        expect(second, isA<QrRejected>());
        expect((second as QrRejected).reason, QrRejectionReason.alreadyUsed);
        expect(second.reason.message, 'El código ya fue utilizado');
      });

      test('el QR de devolución también es de un solo uso', () async {
        final container = appContainer();
        await approveAs(container, Cuentas.laura, 'r-2');
        await switchTo(container, Cuentas.demo);
        final paid = await container.read(rentalActionsProvider).pay('r-2');
        final reception = container.read(receptionActionsProvider);
        await reception.receive(rentalId: paid.id, itemCondition: 'Bien');
        await reception.deliver(
          rentalId: paid.id,
          scannedToken: paid.ticket!.token,
        );
        final rental = (await container
            .read(rentalActionsProvider)
            .registerReturn(paid.id));
        final payload = rental.returnTicket!.payload;

        final result = await reception.validateAny(payload);
        expect(result, isA<QrRejected>());
        expect((result as QrRejected).reason, QrRejectionReason.alreadyUsed);
      });
    });
  });
}
