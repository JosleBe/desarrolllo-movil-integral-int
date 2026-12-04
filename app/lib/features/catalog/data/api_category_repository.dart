import 'package:dio/dio.dart';

import '../../../core/network/api_json.dart';
import '../domain/category.dart';
import '../domain/category_repository.dart';

/// Categorías en el servidor (HU-34 navegación con conteo, HU-48 gestión
/// del Administrador con baja lógica y bitácora).
class ApiCategoryRepository implements CategoryRepository {
  ApiCategoryRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<CategoryInfo>> listWithCounts({bool includeInactive = false}) =>
      _guard(() async {
        final res = await _dio.get<List<dynamic>>(
          includeInactive ? '/admin/categories' : '/categories',
        );
        return ApiJson.list(res.data).map(categoryFromJson).toList();
      });

  @override
  Future<CategoryInfo> create(CategoryDraft draft) => _guard(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/admin/categories',
      data: _draft(draft),
    );
    return categoryFromJson(res.data!);
  });

  @override
  Future<CategoryInfo> rename(String id, CategoryDraft draft) =>
      _guard(() async {
        final res = await _dio.patch<Map<String, dynamic>>(
          '/admin/categories/$id',
          data: _draft(draft),
        );
        return categoryFromJson(res.data!);
      });

  @override
  Future<CategoryInfo> setActive({
    required String id,
    required bool active,
    String? reason,
  }) => _guard(() async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/admin/categories/$id/active',
      data: {'active': active, 'reason': ?reason},
    );
    return categoryFromJson(res.data!);
  });

  static Map<String, dynamic> _draft(CategoryDraft draft) => {
    'name': draft.name.trim(),
    if (draft.slug != null && draft.slug!.trim().isNotEmpty)
      'slug': draft.slug!.trim(),
    if (draft.description != null && draft.description!.trim().isNotEmpty)
      'description': draft.description!.trim(),
  };

  static CategoryInfo categoryFromJson(Map<String, dynamic> json) =>
      CategoryInfo(
        id: ApiJson.text(json['id']),
        name: ApiJson.text(json['name']),
        slug: ApiJson.text(json['slug']),
        description: ApiJson.textOrNull(json['description']),
        active: json['active'] as bool? ?? true,
        count: ApiJson.integer(json['count']),
      );

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) throw const DuplicateCategory();
      throw CategoryException(
        ApiJson.isNetwork(e)
            ? ApiJson.networkMessage
            : ApiJson.errorMessage(e) ?? 'No pudimos actualizar las categorías.',
      );
    }
  }
}
