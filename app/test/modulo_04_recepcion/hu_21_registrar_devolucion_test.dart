import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/presentation/incidence_form_page.dart';
import 'package:sruu/features/reception/presentation/providers/reception_providers.dart';
import 'package:sruu/features/reception/presentation/transaction_page.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-21 · Registrar la devolución (RF-15, RF-16).
void main() {
  group('HU-21 Registrar la devolución', () {
    group('Unitarias', () {
      test('devolver → DEVUELTA y retornar al Vendedor → FINALIZADA', () async {
        final repo = MockRentalRepository();
        // r-0 está EN RENTA en el sembrado.
        final returnedAt = DateTime.now();
        final returned = await repo.registerReturn(
          rentalId: 'r-0',
          itemCondition: 'Pantalla intacta',
          returnedAt: returnedAt,
        );
        expect(returned.status, RentalStatus.returned);
        expect(returned.returnedAt, returnedAt);
        expect(returned.itemConditionNote, 'Pantalla intacta');
        expect(returned.history.last.at, returnedAt);

        final finished = await repo.returnToSeller(
          rentalId: 'r-0',
          handledBy: 'Op',
        );
        expect(finished.status, RentalStatus.finished);
        expect(finished.history.last.actor, 'Op');
      });

      test('no se retorna al Vendedor sin devolución previa', () async {
        final repo = MockRentalRepository();
        await expectLater(
          repo.returnToSeller(rentalId: 'r-0', handledBy: 'Op'),
          throwsA(isA<InvalidRentalTransition>()),
        );
      });

      test('no se registra devolución de una renta no entregada', () async {
        final repo = MockRentalRepository();
        await expectLater(
          repo.registerReturn(rentalId: 'r-1', itemCondition: 'x'),
          throwsA(isA<InvalidRentalTransition>()),
        );
      });
    });

    group('Integración', () {
      test('Recepción cierra el ciclo y la cola se actualiza', () async {
        final container = appContainer();
        await signIn(container);
        final reception = container.read(receptionActionsProvider);

        await reception.registerReturn(rentalId: 'r-0', itemCondition: 'Bien');
        await reception.returnToSeller(rentalId: 'r-0');

        final rental = await container.read(rentalDetailProvider('r-0').future);
        expect(rental!.status, RentalStatus.finished);
        final queue = await container.read(receptionQueueProvider.future);
        expect(queue.map((r) => r.id), isNot(contains('r-0')));
      });

      testWidgets('desde la misma pantalla se abre una incidencia', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: TransactionPage(rentalId: 'r-0')),
          ),
        );
        await settle(tester);

        expect(find.text('Registrar devolución'), findsWidgets);
        final report = find.text('Reportar incidencia');
        await tester.scrollUntilVisible(
          report,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(report);
        await settle(tester);

        expect(find.byType(IncidenceFormPage), findsOneWidget);
      });
    });
  });
}
