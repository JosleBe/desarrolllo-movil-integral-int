import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/catalog_filters.dart';
import 'package:sruu/features/catalog/domain/listing_repository.dart';
import 'package:sruu/features/catalog/presentation/listing_form_page.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';
import 'package:sruu/features/catalog/presentation/providers/listing_actions.dart';

import '../_support/sruu_test_harness.dart';

/// HU-06 · Publicar un útil (RF-05).
void main() {
  group('HU-06 Publicar un útil', () {
    group('Unitarias', () {
      test(
        'con los campos obligatorios se crea activa y aparece en el catálogo',
        () async {
          final repo = MockListingRepository();
          final listing = await repo.create(
            ownerId: 'u-v',
            ownerName: 'Vendedora',
            draft: draftListing(title: '  Microscopio escolar  '),
          );

          expect(listing.title, 'Microscopio escolar');
          expect(listing.status, ListingStatus.active);
          expect(listing.category, Category.other);
          expect(listing.condition, ItemCondition.good);
          final found = await repo.search(
            const CatalogFilters(query: 'microscopio'),
          );
          expect(found.map((l) => l.id), contains(listing.id));
        },
      );

      test('sin nombre o descripción se rechaza', () async {
        final repo = MockListingRepository();
        await expectLater(
          repo.create(
            ownerId: 'u-v',
            ownerName: 'V',
            draft: const ListingDraft(
              title: ' ',
              description: 'x',
              category: Category.book,
              condition: ItemCondition.good,
              prices: [PriceOption(period: RentalPeriod.day, amount: 10)],
            ),
          ),
          throwsA(isA<InvalidListingData>()),
        );
      });
    });

    group('Integración', () {
      test('el Vendedor publica y el catálogo se refresca solo', () async {
        final container = appContainer();
        await signIn(container);
        final before = await container.read(catalogResultsProvider.future);

        final listing = await container
            .read(listingActionsProvider)
            .create(draftListing(title: 'Protoboard grande'));

        final after = await container.read(catalogResultsProvider.future);
        expect(after.length, before.length + 1);
        expect(after.map((l) => l.id), contains(listing.id));
        final mine = await container.read(myListingsProvider.future);
        expect(mine.map((l) => l.id), contains(listing.id));
      });

      testWidgets('sin permiso de Vendedor la pantalla deniega el acceso', (
        tester,
      ) async {
        final auth = freshAuthRepository();
        final container = appContainer(auth: auth);
        await tester.runAsync(() async {
          final cuenta = await registerVerified(
            auth,
            email: 'sinventa@utez.edu.mx',
            renter: true,
          );
          await signIn(container, cuenta);
        });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: ListingFormPage()),
          ),
        );
        await tester.pump();

        expect(find.text('Acceso denegado'), findsOneWidget);
        expect(find.text('Nueva publicación'), findsNothing);
      });

      testWidgets('el formulario publica un útil desde "Vender"', (
        tester,
      ) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester);
        await settle(tester);
        await tester.tap(find.text('Vender').last);
        await settle(tester);
        await tester.tap(find.text('Publicar').first);
        await settle(tester);

        expect(find.text('Nueva publicación'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nombre del útil *'),
          'Calibrador vernier',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Descripción *'),
          'Calibrador de acero inoxidable.',
        );
        final dayRow = find.ancestor(
          of: find.text('Por día'),
          matching: find.byType(Row),
        );
        await tester.ensureVisible(dayRow.first);
        await tester.tap(
          find.descendant(of: dayRow.first, matching: find.byType(Checkbox)),
        );
        await tester.pump();
        await tester.enterText(
          find.descendant(
            of: dayRow.first,
            matching: find.byType(TextFormField),
          ),
          '35',
        );
        final publish = find.widgetWithText(FilledButton, 'Publicar');
        await tester.ensureVisible(publish);
        await tester.tap(publish);
        await settle(tester);

        expect(find.text('Calibrador vernier'), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    });
  });
}
