import '../domain/catalog_enums.dart';
import '../domain/catalog_filters.dart';
import '../domain/category.dart';
import '../domain/category_repository.dart';
import '../domain/listing_repository.dart';

/// Categorías en memoria derivadas del catálogo mock.
class MockCategoryRepository implements CategoryRepository {
  MockCategoryRepository(this._listings) {
    for (final category in Category.values) {
      final slug = _slugFromEnum(category);
      _categories[slug] = CategoryInfo(
        id: 'cat-$slug',
        name: category.label,
        slug: slug,
        count: 0,
        description: 'Categoría ${category.label.toLowerCase()}',
      );
    }
  }

  final ListingRepository _listings;
  final Map<String, CategoryInfo> _categories = {};

  static String _slugFromEnum(Category category) {
    return category.name
        .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m.group(1)}_${m.group(2)}')
        .toLowerCase();
  }

  static String _slugFromName(String name) {
    return name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9áéíóúñ]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
  }

  @override
  Future<List<CategoryInfo>> listWithCounts({bool includeInactive = false}) async {
    final listings = await _listings.search(const CatalogFilters());
    return _categories.values
        .where((category) => includeInactive || category.active)
        .map((category) => category.copyWith(
              count: listings.where((listing) {
                final source = listing.category;
                return _slugFromEnum(source) == category.slug;
              }).length,
            ))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Future<CategoryInfo> create(CategoryDraft draft) async {
    final name = draft.name.trim();
    final slug = (draft.slug?.trim().isNotEmpty ?? false)
        ? _slugFromName(draft.slug!)
        : _slugFromName(name);
    if (name.isEmpty || slug.isEmpty) {
      throw const CategoryException('Nombre e identificador son obligatorios');
    }
    if (_categories.values.any(
      (c) => c.name.toLowerCase() == name.toLowerCase() || c.slug == slug,
    )) {
      throw const DuplicateCategory();
    }
    final category = CategoryInfo(
      id: 'cat-$slug',
      name: name,
      slug: slug,
      count: 0,
      description: draft.description?.trim().isEmpty ?? true
          ? null
          : draft.description!.trim(),
    );
    _categories[slug] = category;
    return category;
  }

  @override
  Future<CategoryInfo> rename(String id, CategoryDraft draft) async {
    final current = _byId(id);
    final name = draft.name.trim();
    final slug = (draft.slug?.trim().isNotEmpty ?? false)
        ? _slugFromName(draft.slug!)
        : current.slug;
    if (name.isEmpty) throw const CategoryException('El nombre es obligatorio');
    if (_categories.values.any(
      (c) => c.id != id && c.name.toLowerCase() == name.toLowerCase(),
    )) {
      throw const DuplicateCategory();
    }
    final updated = current.copyWith(
      name: name,
      slug: slug,
      description: draft.description,
      clearDescription: draft.description == null,
    );
    if (slug != current.slug) {
      _categories.remove(current.slug);
      _categories[slug] = updated;
    } else {
      _categories[slug] = updated;
    }
    return updated;
  }

  @override
  Future<CategoryInfo> setActive({
    required String id,
    required bool active,
    String? reason,
  }) async {
    final current = _byId(id);
    final updated = current.copyWith(active: active);
    _categories[updated.slug] = updated;
    return updated;
  }

  CategoryInfo _byId(String id) {
    return _categories.values.firstWhere(
      (category) => category.id == id,
      orElse: () => throw const CategoryException('No existe esa categoría'),
    );
  }
}
