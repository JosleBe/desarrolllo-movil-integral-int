import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';
import 'package:sruu/features/catalog/presentation/listing_form_page.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';
import 'package:sruu/features/catalog/presentation/providers/listing_actions.dart';
import 'package:sruu/features/catalog/presentation/widgets/listing_image.dart';

import '../_support/sruu_test_harness.dart';

/// HU-09 · Galería de imágenes por artículo (RF-06, RNF-06).
void main() {
  const fotos = ['mock://frente', 'mock://lado', 'mock://detalle'];

  group('HU-09 Galería de imágenes por artículo', () {
    group('Unitarias', () {
      test('guarda varias imágenes en el orden elegido', () async {
        final repo = MockListingRepository();
        final l = await repo.create(
          ownerId: 'u-v',
          ownerName: 'V',
          draft: draftListing(imageUrls: fotos),
        );
        expect(l.imageUrls, fotos);
      });

      test('se puede eliminar cualquier imagen después de publicar', () async {
        final repo = MockListingRepository();
        final l = await repo.create(
          ownerId: 'u-v',
          ownerName: 'V',
          draft: draftListing(imageUrls: fotos),
        );
        final updated = await repo.update(
          listingId: l.id,
          ownerId: 'u-v',
          draft: draftListing(imageUrls: [fotos[0], fotos[2]]),
        );
        expect(updated.imageUrls, ['mock://frente', 'mock://detalle']);
      });
    });

    group('Integración', () {
      test(
        'las fotos editadas se reflejan en el detalle del catálogo',
        () async {
          final container = appContainer();
          await signIn(container);
          final listing = await container
              .read(listingActionsProvider)
              .create(draftListing(imageUrls: fotos));

          await container
              .read(listingActionsProvider)
              .update(listing.id, draftListing(imageUrls: const []));

          final detail = await container.read(
            listingDetailProvider(listing.id).future,
          );
          expect(detail!.imageUrls, isEmpty);
        },
      );

      testWidgets('el editor previsualiza y permite quitar fotos', (
        tester,
      ) async {
        final container = appContainer();
        late final dynamic listing;
        await tester.runAsync(() async {
          await signIn(container);
          listing = await container
              .read(listingActionsProvider)
              .create(draftListing(imageUrls: fotos));
        });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(home: ListingFormPage(listing: listing)),
          ),
        );
        await tester.pump();

        expect(find.text('Fotos del artículo'), findsOneWidget);
        expect(find.byType(ListingImage), findsNWidgets(3));
        await tester.ensureVisible(find.byTooltip('Quitar foto 2'));
        await tester.tap(find.byTooltip('Quitar foto 2'));
        await tester.pump();
        expect(find.byType(ListingImage), findsNWidgets(2));
      });
    });
  });
}
