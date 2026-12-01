import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/account.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/catalog/presentation/providers/listing_actions.dart';
import 'package:sruu/features/reception/presentation/providers/reception_providers.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/late_fee.dart';
import 'package:sruu/features/rentals/domain/rental.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';
import 'package:sruu/features/rentals/presentation/widgets/rental_widgets.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';

import '../_support/sruu_test_harness.dart';

Rental _onRent(DateTime due) => Rental(
  id: 'r',
  listingId: 'l',
  listingTitle: 'Artículo',
  renterId: 'u-r',
  renterName: 'R',
  ownerId: 'u-o',
  ownerName: 'O',
  period: RentalPeriod.day,
  startDate: due.subtract(const Duration(days: 2)),
  endDate: due,
  amount: 50,
  status: RentalStatus.onRent,
);

/// HU-39 · Cargos por retraso.
void main() {
  group('HU-39 Cargos por retraso', () {
    group('Unitarias', () {
      final due = DateTime(2026, 4, 1, 12);

      test('a tiempo no hay cargo', () {
        expect(
          LateFeeCalculator.calculate(
            dueAt: due,
            returnedAt: due,
            dailyFee: 25,
          ),
          0,
        );
      });

      test('cada día o fracción de retraso suma el cargo diario', () {
        double fee(Duration late) => LateFeeCalculator.calculate(
          dueAt: due,
          returnedAt: due.add(late),
          dailyFee: 25,
        );
        expect(fee(const Duration(minutes: 1)), 25);
        expect(fee(const Duration(hours: 24)), 25);
        expect(fee(const Duration(hours: 25)), 50);
        expect(fee(const Duration(days: 3)), 75);
      });

      test('indicador: vence pronto (<24 h) o vencida', () {
        final r = _onRent(due);
        expect(r.dueSoon(due.subtract(const Duration(hours: 30))), isFalse);
        expect(r.dueSoon(due.subtract(const Duration(hours: 5))), isTrue);
        expect(r.isOverdue(due.add(const Duration(minutes: 1))), isTrue);
        expect(r.dueSoon(due.add(const Duration(minutes: 1))), isFalse);
      });

      test(
        'la devolución tardía calcula el cargo con la tarifa de la renta',
        () async {
          final repo = MockRentalRepository();
          // r-0: EN RENTA, vence en 2 días; tarifa por defecto 25.
          final r0 = (await repo.findById('r-0'))!;
          final returned = await repo.registerReturn(
            rentalId: 'r-0',
            itemCondition: 'ok',
            returnedAt: r0.dueAt.add(const Duration(days: 2, hours: 1)),
          );
          expect(returned.lateFee, 75);
          expect(returned.hasLateFee, isTrue);
        },
      );
    });

    group('Integración', () {
      test('el cargo configurado en la publicación viaja a la renta', () async {
        final container = appContainer();
        await signIn(container, Cuentas.pedro);
        final listing = await container
            .read(listingActionsProvider)
            .create(draftListing(lateFeePerDay: 40));
        expect(listing.lateFeePerDay, 40);

        await switchTo(container, Cuentas.laura);
        final rental = await container
            .read(rentalActionsProvider)
            .request(
              rentalRequest(
                listing.id,
                ownerId: listing.ownerId,
                lateFeePerDay: listing.lateFeePerDay,
              ),
              listing: listing,
            );
        expect(rental.lateFeePerDay, 40);
      });

      test(
        'Recepción registra la devolución tardía y avisa del cargo',
        () async {
          final container = appContainer();
          // Flujo completo con un Rentador real para revisar su aviso.
          await approveAs(container, Cuentas.laura, 'r-2');
          await switchTo(container, Cuentas.demo);
          final paid = await container.read(rentalActionsProvider).pay('r-2');
          final reception = container.read(receptionActionsProvider);
          await reception.receive(rentalId: paid.id, itemCondition: 'ok');
          await reception.deliver(
            rentalId: paid.id,
            scannedToken: paid.ticket!.token,
          );

          final returned = await container
              .read(rentalActionsProvider)
              .registerReturn(
                paid.id,
                returnedAt: paid.dueAt.add(const Duration(hours: 30)),
              );

          expect(returned.lateFee, 2 * paid.lateFeePerDay);
          final notices = await container.read(notificationsProvider.future);
          expect(
            notices.any((n) => n.type == NotificationType.lateFee),
            isTrue,
          );
        },
      );

      testWidgets('la renta activa muestra el indicador de vencimiento', (
        tester,
      ) async {
        final due = DateTime(2026, 4, 1, 12);
        Future<void> pumpBadge(DateTime now) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DueBadge(rental: _onRent(due), now: now),
            ),
          ),
        );

        await pumpBadge(due.subtract(const Duration(days: 3)));
        expect(find.byType(Text), findsNothing);

        await pumpBadge(due.subtract(const Duration(hours: 3)));
        expect(find.textContaining('Devuelve en'), findsOneWidget);

        await pumpBadge(due.add(const Duration(hours: 3)));
        expect(find.textContaining('Venció hace'), findsOneWidget);
      });
    });
  });
}
