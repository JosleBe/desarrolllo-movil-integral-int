import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/earnings_period.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';
import 'package:sruu/features/rentals/presentation/seller_earnings_page.dart';

import '../_support/sruu_test_harness.dart';

/// HU-37 · Ver ganancias del Vendedor.
void main() {
  group('HU-37 Ver ganancias del Vendedor', () {
    group('Unitarias', () {
      test('suma los pagos del Vendedor y desglosa por artículo', () async {
        final repo = MockRentalRepository();
        await confirmedRental(repo, ownerId: 'u-g', listingId: 'l-a');
        await confirmedRental(
          repo,
          ownerId: 'u-g',
          listingId: 'l-a',
          startIn: const Duration(days: 10),
        );
        await confirmedRental(repo, ownerId: 'u-g', listingId: 'l-b');

        final e = await repo.getSellerEarnings(ownerId: 'u-g');
        final perRental = (await repo.listForSeller('u-g')).first.amount;

        expect(e.totalRentalsCount, 3);
        expect(e.totalEarnings, perRental * 3);
        expect(e.byListing.first.listingId, 'l-a');
        expect(e.byListing.first.completedRentalsCount, 2);
        expect(e.chartPoints, hasLength(3));
      });

      test('filtra por artículo', () async {
        final repo = MockRentalRepository();
        await confirmedRental(repo, ownerId: 'u-g', listingId: 'l-a');
        await confirmedRental(repo, ownerId: 'u-g', listingId: 'l-b');
        final e = await repo.getSellerEarnings(
          ownerId: 'u-g',
          listingId: 'l-b',
        );
        expect(e.totalRentalsCount, 1);
        expect(e.byListing.single.listingId, 'l-b');
      });

      test('filtra por periodo (los pagos antiguos quedan fuera)', () async {
        final repo = MockRentalRepository();
        // r-3 sembrada: pagada hace 10 días por u-laura como Vendedora.
        final all = await repo.getSellerEarnings(ownerId: 'u-laura');
        final week = await repo.getSellerEarnings(
          ownerId: 'u-laura',
          period: EarningsPeriod.week,
        );
        expect(all.totalRentalsCount, 1);
        expect(week.isEmpty, isTrue);
      });

      test(
        'una renta cancelada y reembolsada no cuenta como ingreso',
        () async {
          final repo = MockRentalRepository();
          final r = await confirmedRental(repo, ownerId: 'u-g');
          await repo.cancelBySeller(rentalId: r.id, creditAmount: r.amount);
          final e = await repo.getSellerEarnings(ownerId: 'u-g');
          expect(e.totalEarnings, 0);
          expect(e.isEmpty, isTrue);
        },
      );
    });

    group('Integración', () {
      test('los filtros del panel recalculan los ingresos', () async {
        final container = appContainer();
        await signIn(container);
        final all = await container.read(sellerEarningsProvider.future);
        container
            .read(sellerEarningsPeriodFilterProvider.notifier)
            .set(EarningsPeriod.week);
        final week = await container.read(sellerEarningsProvider.future);
        container
            .read(sellerEarningsListingFilterProvider.notifier)
            .set('nada');
        final none = await container.read(sellerEarningsProvider.future);

        expect(all.totalEarnings, greaterThan(0));
        expect(week.period, EarningsPeriod.week);
        expect(none.isEmpty, isTrue);
      });

      testWidgets('el panel muestra el total del Vendedor', (tester) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: SellerEarningsPage()),
          ),
        );
        await settle(tester);
        expect(find.text('Ganancias e Ingresos'), findsOneWidget);
        expect(find.textContaining('Calculadora'), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    });
  });
}
