import 'category.dart';

/// Contrato de categorías para navegación (HU-34) y administración (HU-48).
abstract interface class CategoryRepository {
  Future<List<CategoryInfo>> listWithCounts({bool includeInactive = false});

  Future<CategoryInfo> create(CategoryDraft draft);

  Future<CategoryInfo> rename(String id, CategoryDraft draft);

  /// Baja lógica: la categoría y sus artículos se conservan (HU-48).
  Future<CategoryInfo> setActive({
    required String id,
    required bool active,
    String? reason,
  });
}
