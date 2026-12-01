import 'catalog_enums.dart';

/// Categoría del catálogo con conteo de artículos (HU-34, HU-48).
class CategoryInfo {
  const CategoryInfo({
    required this.id,
    required this.name,
    required this.slug,
    required this.count,
    this.description,
    this.active = true,
  });

  final String id;
  final String name;
  final String slug;
  final String? description;
  final bool active;
  final int count;

  CategoryInfo copyWith({
    String? name,
    String? slug,
    String? description,
    bool? active,
    int? count,
    bool clearDescription = false,
  }) {
    return CategoryInfo(
      id: id,
      name: name ?? this.name,
      slug: slug ?? this.slug,
      description: clearDescription ? null : (description ?? this.description),
      active: active ?? this.active,
      count: count ?? this.count,
    );
  }

  /// Categoría del enum usada por los filtros, si corresponde a una conocida.
  Category? get catalogCategory {
    for (final category in Category.values) {
      if (category.name == slug ||
          slugOf(category) == slug ||
          category.label == name) {
        return category;
      }
    }
    return null;
  }

  /// Identificador estable de una categoría del enum (`drawingKit` →
  /// `drawing_kit`). No cambia al renombrar la categoría (HU-48).
  static String slugOf(Category category) => category.name
      .replaceAllMapped(
        RegExp('([a-z])([A-Z])'),
        (m) => '${m.group(1)}_${m.group(2)}',
      )
      .toLowerCase();
}

/// Datos para crear o editar una categoría (HU-48).
class CategoryDraft {
  const CategoryDraft({required this.name, this.slug, this.description});

  final String name;
  final String? slug;
  final String? description;
}

class CategoryException implements Exception {
  const CategoryException(this.message);
  final String message;
  @override
  String toString() => 'CategoryException: $message';
}

class DuplicateCategory extends CategoryException {
  const DuplicateCategory()
    : super('Ya existe una categoría con ese nombre o identificador');
}

class CategoryHasNoFilter extends CategoryException {
  const CategoryHasNoFilter()
    : super('Esta categoría aún no es compatible con los filtros del catálogo');
}
