import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';
import 'package:sruu/features/catalog/presentation/favorites_page.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';
import 'package:sruu/features/catalog/presentation/widgets/favorite_button.dart';

import '../_support/sruu_test_harness.dart';

/// HU-32 · Favoritos / lista de deseos.
void main() {
  group('HU-32 Favoritos', () {
    group('Unitarias', () {
      test('marca, desmarca y separa los favoritos por usuario', () async {
        final repo = MockListingRepository();
        await repo.setFavorite(userId: 'a', listingId: 'l-0', favorite: true);
        await repo.setFavorite(userId: 'a', listingId: 'l-3', favorite: true);
        await repo.setFavorite(userId: 'b', listingId: 'l-1', favorite: true);
        await repo.setFavorite(userId: 'a', listingId: 'l-0', favorite: false);

        expect(await repo.listFavoriteIds('a'), ['l-3']);
        expect(await repo.listFavoriteIds('b'), ['l-1']);
      });

      test('ignora artículos inexistentes', () async {
        final repo = MockListingRepository();
        await repo.setFavorite(userId: 'a', listingId: 'nope', favorite: true);
        expect(await repo.listFavoriteIds('a'), isEmpty);
      });
    });

    group('Integración', () {
      test(
        'la lista de favoritos se sincroniza al marcar y desmarcar',
        () async {
          final container = appContainer();
          await signIn(container);
          final actions = container.read(favoriteActionsProvider);

          await actions.toggle('l-3', favorite: true);
          final list = await container.read(favoritesProvider.future);
          expect(list.single.title, 'Multímetro digital');

          await actions.toggle('l-3', favorite: false);
          expect(await container.read(favoritesProvider.future), isEmpty);
        },
      );

      testWidgets('el corazón de la tarjeta alterna y la lista lo muestra', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: Scaffold(body: FavoriteButton(listingId: 'l-3')),
            ),
          ),
        );
        await settle(tester);

        await tester.tap(find.byTooltip('Agregar a favoritos'));
        await settle(tester);
        expect(find.byTooltip('Quitar de favoritos'), findsOneWidget);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: FavoritesPage()),
          ),
        );
        await settle(tester);
        expect(find.text('Multímetro digital'), findsWidgets);
      });
    });
  });
}
