import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/catalog_filters.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-33 · Filtros del catálogo (RF-07).
void main() {
  group('HU-33 Filtros del catálogo', () {
    group('Unitarias', () {
      test('copyWith combina y limpia filtros individuales', () {
        const base = CatalogFilters(
          category: Category.book,
          minPrice: 10,
          maxPrice: 50,
          onlyAvailable: true,
        );
        final cleared = base.copyWith(clearCategory: true, clearMaxPrice: true);
        expect(cleared.category, isNull);
        expect(cleared.maxPrice, isNull);
        expect(cleared.minPrice, 10);
        expect(cleared.onlyAvailable, isTrue);
      });
    });

    group('Integración', () {
      test('categoría + precio + disponibilidad combinados', () async {
        final container = appContainer();
        await signIn(container);
        final f = container.read(catalogFiltersProvider.notifier);

        f.setCategory(Category.laptop);
        f.setOnlyAvailable(true);
        expect(
          await container.read(catalogResultsProvider.future),
          isEmpty,
          reason: 'la laptop sembrada no está disponible',
        );

        f.setOnlyAvailable(false);
        f.setPriceRange(min: 20, max: 200);
        final laptops = await container.read(catalogResultsProvider.future);
        expect(laptops.single.category, Category.laptop);
      });

      test('un solo botón limpia todos los filtros', () async {
        final container = appContainer();
        await signIn(container);
        final f = container.read(catalogFiltersProvider.notifier);
        f.setQuery('x');
        f.setCategory(Category.book);
        f.setPeriod(RentalPeriod.hour);
        f.setPriceRange(min: 1, max: 2);
        f.setOnlyAvailable(true);

        f.clear();

        expect(container.read(catalogFiltersProvider).isEmpty, isTrue);
      });

      testWidgets('el panel de filtros aplica y limpia desde la UI', (
        tester,
      ) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester);
        await settle(tester);

        await tester.tap(find.byTooltip('Filtros'));
        await settle(tester);
        expect(find.text('Categoría'), findsWidgets);
        expect(find.text('Rango de precio'), findsOneWidget);
        await tester.tap(find.text('Solo disponibles'));
        await tester.pump();
        await tester.tap(find.text('Ver resultados'));
        await settle(tester);

        expect(find.text('Laptop Dell para prácticas'), findsNothing);

        // Un solo botón limpia todo desde el panel.
        await tester.tap(find.byTooltip('Filtros'));
        await settle(tester);
        await tester.tap(find.text('Limpiar'));
        await settle(tester);
        await tester.tapAt(const Offset(10, 10));
        await settle(tester);
        await tester.scrollUntilVisible(
          find.text('Laptop Dell para prácticas'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Laptop Dell para prácticas'), findsWidgets);
      });
    });
  });
}
