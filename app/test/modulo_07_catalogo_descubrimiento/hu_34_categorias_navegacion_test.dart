import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/data/mock_category_repository.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/category.dart';
import 'package:sruu/features/catalog/presentation/categories_page.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-34 · Categorías y navegación por catálogo.
void main() {
  group('HU-34 Categorías y navegación', () {
    group('Unitarias', () {
      test('cada categoría trae el conteo de artículos activos', () async {
        final repo = MockCategoryRepository(MockListingRepository());
        final categories = await repo.listWithCounts();
        int count(String name) =>
            categories.firstWhere((c) => c.name == name).count;

        expect(count('Calculadora'), 1);
        expect(count('Multímetro'), 1);
        expect(count('Libro'), 0, reason: 'el libro sembrado está pausado');
      });

      test(
        'cada categoría se vincula a su filtro, incluso renombrada',
        () async {
          final repo = MockCategoryRepository(MockListingRepository());
          final kit = (await repo.listWithCounts()).firstWhere(
            (c) => c.name == 'Estuche de dibujo',
          );
          expect(kit.catalogCategory, Category.drawingKit);

          final renamed = await repo.rename(
            kit.id,
            const CategoryDraft(name: 'Dibujo técnico'),
          );
          expect(renamed.catalogCategory, Category.drawingKit);
        },
      );
    });

    group('Integración', () {
      testWidgets('elegir una categoría lista su catálogo', (tester) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CategoriesPage(),
                      ),
                    ),
                    child: const Text('abrir'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('abrir'));
        await settle(tester);
        expect(find.text('Categorías'), findsOneWidget);

        await tester.tap(find.text('Multímetro'));
        await settle(tester);

        expect(
          container.read(catalogFiltersProvider).category,
          Category.multimeter,
        );
        final results = await tester.runAsync(
          () => container.read(catalogResultsProvider.future),
        );
        expect(results!.single.title, 'Multímetro digital');
      });
    });
  });
}
