import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/listing_repository.dart';
import 'package:sruu/features/catalog/presentation/providers/listing_actions.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';

import '../_support/sruu_test_harness.dart';

/// HU-08 · Definir precio y periodos de renta (RF-05, RF-07).
void main() {
  group('HU-08 Definir precio y periodos de renta', () {
    group('Unitarias', () {
      test(
        'admite varios periodos (hora, día, semana) con su precio',
        () async {
          final repo = MockListingRepository();
          final l = await repo.create(
            ownerId: 'u-v',
            ownerName: 'V',
            draft: draftListing(
              prices: const [
                PriceOption(period: RentalPeriod.hour, amount: 10),
                PriceOption(period: RentalPeriod.day, amount: 50),
                PriceOption(period: RentalPeriod.week, amount: 200),
              ],
            ),
          );
          expect(l.prices, hasLength(3));
          expect(l.lowestPrice, 10);
        },
      );

      test(
        'rechaza publicaciones sin precio, con precio cero o duplicado',
        () async {
          final repo = MockListingRepository();
          for (final prices in [
            const <PriceOption>[],
            const [PriceOption(period: RentalPeriod.day, amount: 0)],
            const [
              PriceOption(period: RentalPeriod.day, amount: 10),
              PriceOption(period: RentalPeriod.day, amount: 20),
            ],
          ]) {
            await expectLater(
              repo.create(
                ownerId: 'u-v',
                ownerName: 'V',
                draft: draftListing(prices: prices),
              ),
              throwsA(isA<InvalidListingData>()),
              reason: 'precios: $prices',
            );
          }
        },
      );

      test('las unidades cobrables redondean hacia arriba con mínimo 1', () {
        final start = DateTime(2026, 1, 1, 8);
        expect(
          rentalUnits(
            RentalPeriod.hour,
            start,
            start.add(const Duration(minutes: 90)),
          ),
          2,
        );
        expect(
          rentalUnits(
            RentalPeriod.day,
            start,
            start.add(const Duration(hours: 25)),
          ),
          2,
        );
        expect(
          rentalUnits(
            RentalPeriod.week,
            start,
            start.add(const Duration(days: 3)),
          ),
          1,
        );
        expect(rentalUnits(RentalPeriod.day, start, start), 1);
      });
    });

    group('Integración', () {
      test('el monto de la renta usa el precio del periodo elegido', () async {
        final container = appContainer();
        await signIn(container, Cuentas.pedro);
        final listing = await container
            .read(listingActionsProvider)
            .create(
              draftListing(
                prices: const [
                  PriceOption(period: RentalPeriod.day, amount: 45),
                ],
              ),
            );
        await switchTo(container, Cuentas.laura);

        final rental = await container
            .read(rentalActionsProvider)
            .request(
              rentalRequest(
                listing.id,
                days: 3,
                ownerId: listing.ownerId,
                unitPrice: listing.prices.first.amount,
              ),
              listing: listing,
            );

        expect(rental.amount, 135);
        expect(rental.period, RentalPeriod.day);
      });

      testWidgets('el detalle muestra precio y periodo antes de solicitar', (
        tester,
      ) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester);
        await tester.tap(find.text('Multímetro digital').first);
        await settle(tester);

        expect(find.text('Precios y periodos'), findsOneWidget);
        expect(find.textContaining('Por día'), findsWidgets);
        expect(find.textContaining('40'), findsWidgets);
        final solicitar = find.widgetWithText(FilledButton, 'Solicitar renta');
        await tester.scrollUntilVisible(solicitar, 200);
        expect(solicitar, findsOneWidget);
      });
    });
  });
}
