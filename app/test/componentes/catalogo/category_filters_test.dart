import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/core/storage/token_storage.dart';
import 'package:sruu/features/admin/domain/admin_repositories.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/auth/data/mock_auth_repository.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/catalog/data/mock_category_repository.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/catalog_filters.dart';
import 'package:sruu/features/catalog/domain/category.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';

void main() {
  test('combinan categoría, precio y disponibilidad (HU-33)', () async {
    final listings = MockListingRepository();

    final results = await listings.search(const CatalogFilters(
      category: Category.calculator,
      minPrice: 20,
      maxPrice: 30,
      onlyAvailable: true,
    ));

    expect(
      results.map((item) => item.title).toList(),
      ['Calculadora científica Casio fx-991'],
    );

    final available = await listings.search(
      const CatalogFilters(onlyAvailable: true),
    );
    expect(
      available.map((item) => item.title),
      isNot(contains('Laptop Dell para prácticas')),
    );
  });

  test('las categorías muestran conteo y navegan al filtro (HU-34)', () async {
    final listings = MockListingRepository();
    final container = ProviderContainer(
      overrides: [listingRepositoryProvider.overrideWithValue(listings)],
    );
    addTearDown(container.dispose);

    final categories = await container.read(categoriesProvider.future);
    final calculator = categories.firstWhere((item) => item.name == 'Calculadora');

    expect(calculator.count, 1);
    expect(calculator.catalogCategory, Category.calculator);

    container.read(catalogFiltersProvider.notifier).setCategory(
          calculator.catalogCategory,
        );
    expect(container.read(catalogFiltersProvider).category, Category.calculator);

    final filtered = await container.read(catalogResultsProvider.future);
    expect(filtered, hasLength(1));
    expect(filtered.single.category, Category.calculator);
  });

  test('alta duplicada y baja lógica con motivo y bitácora (HU-48)', () async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    final tokenStorage = TokenStorage(const FlutterSecureStorage());
    final auth = MockAuthRepository(tokenStorage);
    final listings = MockListingRepository();
    final categories = MockCategoryRepository(listings);
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        listingRepositoryProvider.overrideWithValue(listings),
        categoryRepositoryProvider.overrideWithValue(categories),
      ],
    );
    addTearDown(container.dispose);

    await auth.login(email: 'demo@utez.edu.mx', password: 'demo1234');

    await expectLater(
      categories.create(const CategoryDraft(name: 'Calculadora')),
      throwsA(isA<DuplicateCategory>()),
    );

    final category = (await container.read(adminCategoriesProvider.future))
        .firstWhere((item) => item.name == 'Calculadora');
    final actions = container.read(adminActionsProvider);

    await expectLater(
      actions.setCategoryActive(
        category: category,
        active: false,
        reason: '   ',
      ),
      throwsA(isA<ReasonRequired>()),
    );

    await actions.setCategoryActive(
      category: category,
      active: false,
      reason: 'Fuera de catálogo',
    );

    final publicNames = (await container.read(categoriesProvider.future))
        .map((item) => item.name)
        .toList();
    expect(publicNames, isNot(contains('Calculadora')));

    final adminCategory = (await container.read(adminCategoriesProvider.future))
        .firstWhere((item) => item.id == category.id);
    expect(adminCategory.active, isFalse);

    final audit = await container.read(auditEntriesProvider.future);
    expect(audit.first.action, AuditAction.categoryDeactivated);
    expect(audit.first.reason, 'Fuera de catálogo');
  });
}
