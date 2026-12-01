import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/payment_page.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-14 · Pagar la renta (RF-10).
void main() {
  group('HU-14 Pagar la renta', () {
    group('Unitarias', () {
      test('un pago exitoso pasa por PAGADA y queda CONFIRMADA', () async {
        final repo = MockRentalRepository();
        final rental = await confirmedRental(repo);

        expect(rental.status, RentalStatus.confirmed);
        final states = rental.history.map((e) => e.status).toList();
        expect(
          states,
          containsAllInOrder([RentalStatus.paid, RentalStatus.confirmed]),
        );
      });

      test('el pago guarda fecha, monto y referencia', () async {
        final repo = MockRentalRepository();
        final before = DateTime.now();
        final rental = await confirmedRental(repo);
        final payment = rental.payment!;

        expect(payment.reference, startsWith('PAY-'));
        expect(payment.amount, rental.amount);
        expect(payment.amountPaid, rental.amount);
        expect(payment.paidAt.isBefore(before), isFalse);
      });

      test(
        'si el pago falla la renta sigue sin confirmar y se reintenta',
        () async {
          final repo = MockRentalRepository();
          final pending = await repo.request(
            renterId: 'u-r',
            renterName: 'R',
            request: rentalRequest('l-pay'),
          );
          await repo.approve(rentalId: pending.id);

          await expectLater(
            repo.pay(rentalId: pending.id, forceSuccess: false),
            throwsA(isA<PaymentFailed>()),
          );
          final still = await repo.findById(pending.id);
          expect(still!.status, RentalStatus.approved);
          expect(still.payment, isNull);

          final retried = await repo.pay(rentalId: pending.id);
          expect(retried.status, RentalStatus.confirmed);
        },
      );

      test('no se paga una solicitud sin aprobar', () async {
        final repo = MockRentalRepository();
        final pending = await repo.request(
          renterId: 'u-r',
          renterName: 'R',
          request: rentalRequest('l-np'),
        );
        await expectLater(
          repo.pay(rentalId: pending.id),
          throwsA(isA<InvalidRentalTransition>()),
        );
      });
    });

    group('Integración', () {
      Future<(ProviderContainer, Rental)> aprobadaParaDemo() async {
        final container = appContainer();
        // r-2: solicitud de Usuario Demo sobre un artículo de Laura.
        await approveAs(container, Cuentas.laura, 'r-2');
        await switchTo(container, Cuentas.demo);
        final rental = await container.read(rentalDetailProvider('r-2').future);
        return (container, rental!);
      }

      test('pagar actualiza listados e historial de pagos', () async {
        final (container, rental) = await aprobadaParaDemo();
        await container.read(rentalActionsProvider).pay(rental.id);

        final history = await container.read(paymentHistoryProvider.future);
        expect(history.map((r) => r.id), contains(rental.id));
        final mine = await container.read(myRentalsProvider.future);
        expect(
          mine.firstWhere((r) => r.id == rental.id).status,
          RentalStatus.confirmed,
        );
      });

      testWidgets('pantalla de pago: falla, reintenta y entrega el boleto', (
        tester,
      ) async {
        late ProviderContainer container;
        late Rental rental;
        await tester.runAsync(() async {
          (container, rental) = await aprobadaParaDemo();
        });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(home: PaymentPage(rental: rental)),
          ),
        );
        await settle(tester);

        await tester.tap(find.text('Simular pago exitoso'));
        await tester.pump();
        final pagar = find.textContaining('Pagar \$');
        await tester.ensureVisible(pagar);
        await tester.tap(pagar);
        await settle(tester);
        expect(find.textContaining('puedes reintentar'), findsOneWidget);

        await tester.tap(find.text('Simular pago exitoso'));
        await tester.pump();
        final reintentar = find.text('Reintentar pago');
        await tester.ensureVisible(reintentar);
        await tester.tap(reintentar);
        await settle(tester);

        expect(find.text('Mi boleto'), findsOneWidget);
        expect(find.byType(QrImageView), findsOneWidget);
      });
    });
  });
}
