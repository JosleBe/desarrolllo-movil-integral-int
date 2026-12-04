import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/reception/presentation/providers/reception_providers.dart';
import 'package:sruu/features/reception/presentation/transaction_page.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-19 · Recibir el artículo del Vendedor (RF-13).
void main() {
  group('HU-19 Recibir el artículo del Vendedor', () {
    group('Unitarias', () {
      test(
        'pasa a EN RECEPCIÓN y registra quién, cuándo y en qué estado',
        () async {
          final repo = MockRentalRepository();
          final rental = await confirmedRental(repo);
          final before = DateTime.now();

          final received = await repo.receiveFromSeller(
            rentalId: rental.id,
            itemCondition: 'Rayón leve en la tapa',
            receivedBy: 'Operador 1',
          );

          expect(received.status, RentalStatus.inReception);
          expect(received.itemConditionNote, 'Rayón leve en la tapa');
          expect(received.receivedBy, 'Operador 1');
          expect(received.receivedAt!.isBefore(before), isFalse);
          expect(received.history.last.actor, 'Operador 1');
        },
      );

      test('solo se recibe una renta confirmada', () async {
        final repo = MockRentalRepository();
        final pending = await repo.request(
          renterId: 'u-r',
          renterName: 'R',
          request: rentalRequest('l-r'),
        );
        await expectLater(
          repo.receiveFromSeller(
            rentalId: pending.id,
            itemCondition: 'ok',
            receivedBy: 'Op',
          ),
          throwsA(isA<InvalidRentalTransition>()),
        );
      });
    });

    group('Integración', () {
      test('el operador en sesión queda como responsable', () async {
        final container = appContainer();
        await signIn(container);

        await container
            .read(receptionActionsProvider)
            .receive(rentalId: 'r-1', itemCondition: 'Completo');

        final rental = await container.read(rentalDetailProvider('r-1').future);
        expect(rental!.status, RentalStatus.inReception);
        expect(rental.receivedBy, 'Usuario Demo');
        final queue = await container.read(receptionQueueProvider.future);
        expect(
          queue.firstWhere((r) => r.id == 'r-1').status,
          RentalStatus.inReception,
        );
      });

      testWidgets('la transacción registra la recepción con su estado', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: TransactionPage(rentalId: 'r-1')),
          ),
        );
        await settle(tester);

        final field = find.widgetWithText(TextField, 'Estado del artículo');
        await tester.ensureVisible(field);
        await tester.enterText(field, 'Sin daños, con estuche');
        final button = find.text('Registrar recepción');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await settle(tester);

        expect(find.text('Artículo recibido (EN RECEPCIÓN)'), findsOneWidget);
        expect(find.text('Sin daños, con estuche'), findsWidgets);
      });
    });
  });
}
