import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/catalog_filters.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-10 · Búsqueda avanzada en el catálogo (RF-07, RNF-04).
void main() {
  group('HU-10 Búsqueda avanzada en el catálogo', () {
    group('Unitarias', () {
      test(
        'busca por texto en título y descripción sin importar mayúsculas',
        () async {
          final repo = MockListingRepository();
          final byTitle = await repo.search(
            const CatalogFilters(query: 'CASIO'),
          );
          final byDescription = await repo.search(
            const CatalogFilters(query: 'electrónica'),
          );
          expect(byTitle.single.title, contains('Casio'));
          expect(byDescription.single.title, 'Multímetro digital');
        },
      );

      test('combina categoría, periodo y rango de precio', () async {
        final repo = MockListingRepository();
        final found = await repo.search(
          const CatalogFilters(
            category: Category.laptop,
            period: RentalPeriod.hour,
            minPrice: 20,
            maxPrice: 40,
          ),
        );
        expect(found.single.title, 'Laptop Dell para prácticas');

        final none = await repo.search(
          const CatalogFilters(category: Category.laptop, maxPrice: 10),
        );
        expect(none, isEmpty);
      });

      test('solo disponibles oculta lo reservado', () async {
        final repo = MockListingRepository();
        final all = await repo.search(const CatalogFilters());
        final available = await repo.search(
          const CatalogFilters(onlyAvailable: true),
        );
        expect(available.length, lessThan(all.length));
        expect(available.every((l) => l.available), isTrue);
      });

      test('el filtro vacío se reconoce para limpiar la búsqueda', () {
        expect(const CatalogFilters().isEmpty, isTrue);
        expect(const CatalogFilters(query: ' ').isEmpty, isTrue);
        expect(const CatalogFilters(onlyAvailable: true).isEmpty, isFalse);
      });
    });

    group('Integración', () {
      test('los resultados se recalculan al cambiar los filtros', () async {
        final container = appContainer();
        await signIn(container);
        final filters = container.read(catalogFiltersProvider.notifier);

        final all = await container.read(catalogResultsProvider.future);
        filters.setCategory(Category.calculator);
        final calc = await container.read(catalogResultsProvider.future);
        filters.setPriceRange(min: 100);
        final none = await container.read(catalogResultsProvider.future);
        filters.clear();
        final again = await container.read(catalogResultsProvider.future);

        expect(calc.every((l) => l.category == Category.calculator), isTrue);
        expect(calc.length, lessThan(all.length));
        expect(none, isEmpty);
        expect(again.length, all.length);
      });

      testWidgets('sin coincidencias muestra mensaje y sugerencias', (
        tester,
      ) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester);
        await tester.enterText(
          find.widgetWithText(TextField, 'Buscar útiles...'),
          'xyz-no-existe',
        );
        await settle(tester);

        expect(find.text('Sin coincidencias'), findsOneWidget);
        expect(find.text('Limpiar filtros'), findsOneWidget);
        await tester.tap(find.text('Limpiar filtros'));
        await settle(tester);
        expect(find.text('Sin coincidencias'), findsNothing);
      });

      testWidgets('el catálogo es usable en pantalla de PC', (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await pumpSruuApp(tester);
        await loginThroughUi(tester);
        await settle(tester);

        expect(find.text('Multímetro digital'), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    });
  });
}
