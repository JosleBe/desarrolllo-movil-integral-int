import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/catalog_filters.dart';
import 'package:sruu/features/catalog/domain/listing_repository.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';
import 'package:sruu/features/catalog/presentation/providers/listing_actions.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-07 · Editar, pausar y eliminar publicaciones (RF-05, RN-04).
void main() {
  group('HU-07 Editar, pausar y eliminar publicaciones', () {
    group('Unitarias', () {
      test('una publicación pausada no aparece en el catálogo', () async {
        final repo = MockListingRepository();
        final l = await repo.create(
          ownerId: 'u-v',
          ownerName: 'V',
          draft: draftListing(title: 'Regla T'),
        );
        await repo.setStatus(
          listingId: l.id,
          ownerId: 'u-v',
          status: ListingStatus.paused,
        );
        final found = await repo.search(const CatalogFilters());
        expect(found.map((x) => x.id), isNot(contains(l.id)));

        await repo.setStatus(
          listingId: l.id,
          ownerId: 'u-v',
          status: ListingStatus.active,
        );
        final again = await repo.search(const CatalogFilters());
        expect(again.map((x) => x.id), contains(l.id));
      });

      test('editar actualiza los datos de la publicación', () async {
        final repo = MockListingRepository();
        final l = await repo.create(
          ownerId: 'u-v',
          ownerName: 'V',
          draft: draftListing(title: 'Original'),
        );
        final edited = await repo.update(
          listingId: l.id,
          ownerId: 'u-v',
          draft: draftListing(title: 'Editado'),
        );
        expect(edited.title, 'Editado');
        expect((await repo.findById(l.id))!.title, 'Editado');
      });

      test('solo el dueño puede editar, pausar o eliminar', () async {
        final repo = MockListingRepository();
        final l = await repo.create(
          ownerId: 'u-v',
          ownerName: 'V',
          draft: draftListing(),
        );
        await expectLater(
          repo.update(listingId: l.id, ownerId: 'otro', draft: draftListing()),
          throwsA(isA<NotListingOwner>()),
        );
        await expectLater(
          repo.setStatus(
            listingId: l.id,
            ownerId: 'otro',
            status: ListingStatus.paused,
          ),
          throwsA(isA<NotListingOwner>()),
        );
        await expectLater(
          repo.delete(listingId: l.id, ownerId: 'otro'),
          throwsA(isA<NotListingOwner>()),
        );
      });
    });

    group('Integración', () {
      test('no se elimina con rentas activas o pendientes (RN-04)', () async {
        final container = appContainer();
        await signIn(container, Cuentas.pedro);
        final listing = await container
            .read(listingActionsProvider)
            .create(draftListing(title: 'Fuente de poder'));

        await switchTo(container, Cuentas.laura);
        await container
            .read(rentalActionsProvider)
            .request(
              rentalRequest(listing.id, ownerId: listing.ownerId),
              listing: listing,
            );

        await switchTo(container, Cuentas.pedro);
        await expectLater(
          container.read(listingActionsProvider).delete(listing.id),
          throwsA(isA<ListingHasActiveRentals>()),
        );
      });

      test('sin rentas pendientes el dueño elimina su publicación', () async {
        final container = appContainer();
        await signIn(container, Cuentas.pedro);
        final listing = await container
            .read(listingActionsProvider)
            .create(draftListing(title: 'Soldador'));

        await container.read(listingActionsProvider).delete(listing.id);

        final mine = await container.read(myListingsProvider.future);
        expect(mine.map((l) => l.id), isNot(contains(listing.id)));
      });

      test('pausar rechaza las solicitudes sin pagar y lo avisa', () async {
        final container = appContainer();
        await signIn(container, Cuentas.pedro);
        final listing = await container
            .read(listingActionsProvider)
            .create(draftListing(title: 'Taladro'));
        await switchTo(container, Cuentas.laura);
        final rental = await container
            .read(rentalActionsProvider)
            .request(
              rentalRequest(listing.id, ownerId: listing.ownerId),
              listing: listing,
            );

        await switchTo(container, Cuentas.pedro);
        await container
            .read(listingActionsProvider)
            .setStatus(listing.id, ListingStatus.paused);

        final after = await container
            .read(rentalRepositoryProvider)
            .findById(rental.id);
        expect(after!.status, RentalStatus.rejected);
        final catalogo = await container.read(catalogResultsProvider.future);
        expect(catalogo.map((l) => l.id), isNot(contains(listing.id)));
      });

      test('no se puede modificar una publicación ajena', () async {
        final container = appContainer();
        await signIn(container, Cuentas.pedro);
        final ajena = (await container.read(
          catalogResultsProvider.future,
        )).firstWhere((l) => l.ownerId != 'u-pedro');

        await expectLater(
          container
              .read(listingActionsProvider)
              .update(ajena.id, draftListing()),
          throwsA(isA<NotListingOwner>()),
        );
      });
    });
  });
}
