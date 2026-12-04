import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';
import 'package:sruu/features/catalog/presentation/providers/listing_actions.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';

import '../_support/sruu_test_harness.dart';

/// HU-11 · Disponibilidad en tiempo real (RF-08, RN-04).
void main() {
  group('HU-11 Disponibilidad en tiempo real', () {
    group('Unitarias', () {
      test('una renta pagada ocupa el artículo solo en su lapso', () async {
        final repo = MockRentalRepository();
        final rental = await confirmedRental(
          repo,
          listingId: 'l-x',
          startIn: const Duration(days: 3),
          days: 2,
        );

        final during = await repo.busyListingIds(
          from: rental.startDate.add(const Duration(hours: 1)),
          to: rental.startDate.add(const Duration(hours: 2)),
        );
        final after = await repo.busyListingIds(
          from: rental.endDate.add(const Duration(days: 1)),
          to: rental.endDate.add(const Duration(days: 2)),
        );
        expect(during, contains('l-x'));
        expect(after, isNot(contains('l-x')));
      });

      test('una solicitud sin pagar todavía no ocupa el artículo', () async {
        final repo = MockRentalRepository();
        final start = DateTime.now().add(const Duration(days: 3));
        await repo.request(
          renterId: 'u-r',
          renterName: 'R',
          request: rentalRequest('l-y', startIn: const Duration(days: 3)),
        );
        final busy = await repo.busyListingIds(
          from: start,
          to: start.add(const Duration(hours: 1)),
        );
        expect(busy, isNot(contains('l-y')));
      });
    });

    group('Integración', () {
      test(
        'al pagar otro usuario, el catálogo marca el artículo ocupado',
        () async {
          final container = appContainer();
          await signIn(container, Cuentas.pedro);
          final listing = await container
              .read(listingActionsProvider)
              .create(draftListing(title: 'Cámara réflex'));
          final range = DateTimeRange(
            start: DateTime.now().add(const Duration(days: 1, hours: 2)),
            end: DateTime.now().add(const Duration(days: 1, hours: 3)),
          );
          container.read(availabilityRangeProvider.notifier).set(range);

          await switchTo(container, Cuentas.laura);
          final before = (await container.read(
            catalogResultsProvider.future,
          )).firstWhere((l) => l.id == listing.id);
          expect(before.available, isTrue);

          final rental = await container
              .read(rentalActionsProvider)
              .request(
                rentalRequest(listing.id, ownerId: listing.ownerId),
                listing: listing,
              );
          await approveAs(container, Cuentas.pedro, rental.id);
          await switchTo(container, Cuentas.laura);
          await container.read(rentalActionsProvider).pay(rental.id);

          // Las acciones invalidan el catálogo: no hace falta recargar.
          final after = (await container.read(
            catalogResultsProvider.future,
          )).firstWhere((l) => l.id == listing.id);
          expect(after.available, isFalse);
          final detail = await container.read(
            listingDetailProvider(listing.id).future,
          );
          expect(detail!.isRentable, isFalse);
        },
      );

      test(
        'el filtro "solo disponibles" excluye lo ocupado en el lapso',
        () async {
          final container = appContainer();
          await signIn(container);
          container
              .read(catalogFiltersProvider.notifier)
              .setOnlyAvailable(true);
          final results = await container.read(catalogResultsProvider.future);
          expect(results.every((l) => l.available), isTrue);
        },
      );
    });
  });
}
