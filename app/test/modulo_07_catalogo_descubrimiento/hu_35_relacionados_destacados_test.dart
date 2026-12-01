import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';
import 'package:sruu/features/catalog/presentation/providers/listing_actions.dart';

import '../_support/sruu_test_harness.dart';

/// HU-35 · Artículos relacionados y destacados.
void main() {
  group('HU-35 Relacionados y destacados', () {
    group('Unitarias', () {
      test('destacados: solo activos marcados, con límite', () async {
        final repo = MockListingRepository();
        final featured = await repo.featured();
        expect(featured, isNotEmpty);
        expect(featured.every((l) => l.featured && l.isActive), isTrue);
        expect(await repo.featured(limit: 1), hasLength(1));
      });

      test(
        'relacionados priorizan la misma categoría y excluyen el actual',
        () async {
          final repo = MockListingRepository();
          final otra = await repo.create(
            ownerId: 'u-x',
            ownerName: 'X',
            draft: draftListing(
              title: 'Calculadora graficadora',
              category: Category.calculator,
            ),
          );
          final related = await repo.related('l-0');
          expect(related.first.id, otra.id);
          expect(related.map((l) => l.id), isNot(contains('l-0')));
        },
      );

      test('sin coincidencias de categoría sugiere otros activos', () async {
        final repo = MockListingRepository();
        final related = await repo.related('l-3');
        expect(related, isNotEmpty);
        expect(related.every((l) => l.isActive), isTrue);
      });
    });

    group('Integración', () {
      test('los destacados del inicio se actualizan al moderar', () async {
        final container = appContainer();
        await signIn(container);
        final before = await container.read(featuredListingsProvider.future);
        final mine = before.firstWhere((l) => l.ownerId == 'u-demo');

        await container
            .read(listingActionsProvider)
            .setStatus(mine.id, ListingStatus.paused);

        final after = await container.read(featuredListingsProvider.future);
        expect(after.map((l) => l.id), isNot(contains(mine.id)));
      });

      test('el detalle obtiene relacionados del provider', () async {
        final container = appContainer();
        await signIn(container);
        final related = await container.read(
          relatedListingsProvider('l-1').future,
        );
        expect(related.map((l) => l.id), isNot(contains('l-1')));
      });
    });
  });
}
