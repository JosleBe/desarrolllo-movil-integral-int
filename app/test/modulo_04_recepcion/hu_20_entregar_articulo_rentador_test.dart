import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/reception/presentation/providers/reception_providers.dart';
import 'package:sruu/features/reception/presentation/transaction_page.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/qr_ticket.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-20 · Entregar el artículo al Rentador (RF-14, RN-05).
void main() {
  group('HU-20 Entregar el artículo al Rentador', () {
    group('Unitarias', () {
      test('sin un escaneo exitoso del QR no hay entrega', () async {
        final repo = MockRentalRepository();
        final rental = await confirmedRental(repo);
        await repo.receiveFromSeller(
          rentalId: rental.id,
          itemCondition: 'ok',
          receivedBy: 'Op',
        );
        for (final token in ['', 'otro-token']) {
          await expectLater(
            repo.deliverToRenter(rentalId: rental.id, scannedToken: token),
            throwsA(isA<InvalidRentalTransition>()),
          );
        }
      });

      test('no se entrega si el artículo no está en Recepción', () async {
        final repo = MockRentalRepository();
        final rental = await confirmedRental(repo);
        await expectLater(
          repo.deliverToRenter(
            rentalId: rental.id,
            scannedToken: rental.ticket!.token,
          ),
          throwsA(isA<InvalidRentalTransition>()),
        );
      });

      test('tras la entrega pasa por ENTREGADA a EN RENTA', () async {
        final repo = MockRentalRepository();
        final rental = await confirmedRental(repo);
        await repo.receiveFromSeller(
          rentalId: rental.id,
          itemCondition: 'ok',
          receivedBy: 'Op',
        );
        final onRent = await repo.deliverToRenter(
          rentalId: rental.id,
          scannedToken: rental.ticket!.token,
        );

        expect(onRent.status, RentalStatus.onRent);
        expect(
          onRent.history.map((e) => e.status),
          containsAllInOrder([RentalStatus.delivered, RentalStatus.onRent]),
        );
        expect(onRent.ticket!.used, isTrue);
        expect(onRent.returnTicket!.phase, QrPhase.returnItem);
      });
    });

    group('Integración', () {
      test(
        'la renta sembrada de otra cuenta se entrega sin errores de aviso',
        () async {
          // Regresión: avisar a un Rentador que no tiene cuenta en el mock
          // rompía la entrega (los avisos ahora son de mejor esfuerzo).
          final container = appContainer();
          await signIn(container);
          final reception = container.read(receptionActionsProvider);
          final repo =
              container.read(rentalRepositoryProvider) as MockRentalRepository;
          final valid = await reception.validatePickup(repo.seedPickupPayload);
          final token = repo.seedPickupPayload.split('|')[1];
          expect(valid, isNotNull);

          await reception.receive(rentalId: 'r-1', itemCondition: 'ok');
          await reception.deliver(rentalId: 'r-1', scannedToken: token);

          final rental = await container.read(
            rentalDetailProvider('r-1').future,
          );
          expect(rental!.status, RentalStatus.onRent);
        },
      );

      Future<ProviderContainer> enRecepcion(WidgetTester tester) async {
        final container = appContainer();
        await tester.runAsync(() async {
          await signIn(container);
          await container
              .read(receptionActionsProvider)
              .receive(rentalId: 'r-1', itemCondition: 'ok');
        });
        return container;
      }

      testWidgets('sin QR escaneado solo se ofrece escanear', (tester) async {
        final container = await enRecepcion(tester);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: TransactionPage(rentalId: 'r-1')),
          ),
        );
        await settle(tester);

        expect(find.text('Confirmar entrega'), findsNothing);
        expect(find.text('Escanear QR del Rentador'), findsOneWidget);
      });

      testWidgets('con el QR escaneado se confirma la entrega', (tester) async {
        final container = await enRecepcion(tester);
        final repo =
            container.read(rentalRepositoryProvider) as MockRentalRepository;
        final token = repo.seedPickupPayload.split('|')[1];
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: TransactionPage(rentalId: 'r-1', scannedToken: token),
            ),
          ),
        );
        await settle(tester);

        final button = find.text('Confirmar entrega');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await settle(tester);

        expect(find.text('Artículo entregado (EN RENTA)'), findsOneWidget);
      });
    });
  });
}
