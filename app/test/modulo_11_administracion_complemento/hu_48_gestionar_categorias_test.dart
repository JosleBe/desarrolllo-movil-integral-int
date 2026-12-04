import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/domain/admin_repositories.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/presentation/categories_management_page.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/catalog/data/mock_category_repository.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/catalog_filters.dart';
import 'package:sruu/features/catalog/domain/category.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-48 · Gestionar categorías (RNF-08).
void main() {
  group('HU-48 Gestionar categorías', () {
    group('Unitarias', () {
      test('crea, edita y evita duplicados', () async {
        final repo = MockCategoryRepository(MockListingRepository());
        final created = await repo.create(
          const CategoryDraft(name: 'Material de laboratorio'),
        );
        expect(created.slug, 'material_de_laboratorio');
        await expectLater(
          repo.create(const CategoryDraft(name: 'material de LABORATORIO')),
          throwsA(isA<DuplicateCategory>()),
        );
        final renamed = await repo.rename(
          created.id,
          const CategoryDraft(name: 'Laboratorio', description: 'Batas'),
        );
        expect(renamed.name, 'Laboratorio');
        expect(renamed.description, 'Batas');
      });

      test('el nombre es obligatorio', () async {
        final repo = MockCategoryRepository(MockListingRepository());
        await expectLater(
          repo.create(const CategoryDraft(name: '  ')),
          throwsA(isA<CategoryException>()),
        );
      });

      test('desactivar no borra sus artículos', () async {
        final listings = MockListingRepository();
        final repo = MockCategoryRepository(listings);
        final calc = (await repo.listWithCounts()).firstWhere(
          (c) => c.name == 'Calculadora',
        );

        await repo.setActive(id: calc.id, active: false, reason: 'Revisión');

        final visible = await repo.listWithCounts();
        final all = await repo.listWithCounts(includeInactive: true);
        expect(visible.map((c) => c.id), isNot(contains(calc.id)));
        expect(all.firstWhere((c) => c.id == calc.id).active, isFalse);
        final items = await listings.search(
          const CatalogFilters(category: Category.calculator),
        );
        expect(items, isNotEmpty);
      });
    });

    group('Integración', () {
      test('cada cambio queda en la bitácora', () async {
        final container = appContainer();
        await signIn(container);
        final actions = container.read(adminActionsProvider);

        await actions.createCategory(const CategoryDraft(name: 'Batas'));
        final batas = (await container.read(
          adminCategoriesProvider.future,
        )).firstWhere((c) => c.name == 'Batas');
        await actions.renameCategory(
          batas,
          const CategoryDraft(name: 'Batas de laboratorio'),
        );
        final renamed = (await container.read(
          adminCategoriesProvider.future,
        )).firstWhere((c) => c.id == batas.id);
        await expectLater(
          actions.setCategoryActive(category: renamed, active: false),
          throwsA(isA<ReasonRequired>()),
        );
        await actions.setCategoryActive(
          category: renamed,
          active: false,
          reason: 'Sin uso',
        );
        await actions.setCategoryActive(
          category: renamed.copyWith(active: false),
          active: true,
        );

        final audit = await container
            .read(auditRepositoryProvider)
            .query(const AuditFilters());
        final actionsDone = audit.map((e) => e.action).toSet();
        expect(
          actionsDone,
          containsAll([
            AuditAction.categoryCreated,
            AuditAction.categoryUpdated,
            AuditAction.categoryDeactivated,
            AuditAction.categoryReactivated,
          ]),
        );
        final visible = await container.read(categoriesProvider.future);
        expect(visible.map((c) => c.id), contains(batas.id));
      });

      testWidgets('la pantalla crea una categoría nueva', (tester) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: CategoriesManagementPage()),
          ),
        );
        await settle(tester);

        await tester.tap(find.byTooltip('Nueva categoría'));
        await settle(tester);
        await tester.enterText(
          find.widgetWithText(TextField, 'Nombre'),
          'Instrumentos musicales',
        );
        await tester.tap(find.text('Guardar'));
        await settle(tester);

        expect(find.text('Instrumentos musicales'), findsOneWidget);
      });
    });
  });
}
