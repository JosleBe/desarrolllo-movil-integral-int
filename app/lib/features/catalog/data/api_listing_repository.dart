import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../domain/catalog_enums.dart';
import '../domain/catalog_filters.dart';
import '../domain/listing.dart';
import '../domain/listing_repository.dart';

class ApiListingRepository implements ListingRepository {
  ApiListingRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<Listing>> search(CatalogFilters filters) => _guard(() async {
    final params = <String, dynamic>{};
    if (filters.query.trim().isNotEmpty) params['q'] = filters.query.trim();
    if (filters.category != null) params['category'] = filters.category!.label;
    if (filters.minPrice != null) params['minPrice'] = filters.minPrice;
    if (filters.maxPrice != null) params['maxPrice'] = filters.maxPrice;
    if (filters.period != null) params['period'] = filters.period!.name;
    if (filters.onlyAvailable) params['available'] = true;

    final res = await _dio.get<List<dynamic>>(
      '/listings',
      queryParameters: params,
    );
    return (res.data ?? const [])
        .map((json) => _listing(json as Map<String, dynamic>))
        .toList();
  });

  @override
  Future<Listing?> findById(String id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/listings/$id');
      return _listing(res.data!);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw _mapError(e);
    }
  }

  @override
  Future<List<Listing>> listByOwner(String ownerId) => _guard(() async {
    final res = await _dio.get<List<dynamic>>('/listings/mine');
    return (res.data ?? const [])
        .map((json) => _listing(json as Map<String, dynamic>))
        .toList();
  });

  @override
  Future<Listing> create({
    required String ownerId,
    required String ownerName,
    required ListingDraft draft,
  }) => _guard(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/listings',
      data: _draft(draft, await _uploadLocalImages(draft.imageUrls)),
    );
    return _listing(res.data!);
  });

  @override
  Future<Listing> update({
    required String listingId,
    required String ownerId,
    required ListingDraft draft,
  }) => _guard(() async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/listings/$listingId',
      data: _draft(draft, await _uploadLocalImages(draft.imageUrls)),
    );
    return _listing(res.data!);
  });

  @override
  Future<Listing> setStatus({
    required String listingId,
    required String ownerId,
    required ListingStatus status,
  }) => _guard(() async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/listings/$listingId/status',
      data: {'status': status == ListingStatus.active ? 'ACTIVE' : 'PAUSED'},
    );
    return _listing(res.data!);
  });

  @override
  Future<void> delete({required String listingId, required String ownerId}) =>
      _guard(() => _dio.delete<void>('/listings/$listingId'));

  @override
  Future<List<Listing>> listAll() => _guard(() async {
    final res = await _dio.get<List<dynamic>>('/admin/listings');
    return (res.data ?? const [])
        .map((json) => _listing(json as Map<String, dynamic>))
        .toList();
  });

  @override
  Future<Listing> moderatePause({
    required String listingId,
    required String reason,
  }) => _moderate(listingId, 'PAUSE', reason);

  @override
  Future<void> moderateRemove({
    required String listingId,
    required String reason,
  }) async {
    await _moderate(listingId, 'REMOVE', reason);
  }

  Future<Listing> _moderate(String listingId, String action, String reason) =>
      _guard(() async {
        final res = await _dio.patch<Map<String, dynamic>>(
          '/admin/listings/$listingId/moderate',
          data: {'action': action, 'reason': reason.trim()},
        );
        return _listing(res.data!);
      });

  @override
  Future<List<String>> listFavoriteIds(String userId) => _guard(() async {
    final res = await _dio.get<List<dynamic>>('/favorites');
    return (res.data ?? const []).map((id) => id.toString()).toList();
  });

  @override
  Future<void> setFavorite({
    required String userId,
    required String listingId,
    required bool favorite,
  }) => _guard(
    () => favorite
        ? _dio.post<void>('/favorites/$listingId')
        : _dio.delete<void>('/favorites/$listingId'),
  );

  @override
  Future<List<Listing>> featured({int limit = 4}) => _guard(() async {
    final res = await _dio.get<List<dynamic>>(
      '/listings/featured',
      queryParameters: {'limit': limit},
    );
    return (res.data ?? const [])
        .map((json) => _listing(json as Map<String, dynamic>))
        .toList();
  });

  @override
  Future<List<Listing>> related(String listingId, {int limit = 3}) =>
      _guard(() async {
        final res = await _dio.get<List<dynamic>>(
          '/listings/$listingId/related',
          queryParameters: {'limit': limit},
        );
        return (res.data ?? const [])
            .map((json) => _listing(json as Map<String, dynamic>))
            .toList();
      });

  /// HU-09: las fotos recién elegidas (rutas locales) se suben al servidor,
  /// que las optimiza y guarda en su almacenamiento; la publicación guarda
  /// las URLs públicas. Las que ya son URL se conservan.
  Future<List<String>> _uploadLocalImages(List<String> sources) async {
    final urls = <String>[];
    for (final source in sources) {
      if (_isRemote(source)) {
        urls.add(source);
        continue;
      }
      final bytes = await XFile(source).readAsBytes();
      final name = source.split(RegExp(r'[\\/]')).last;
      final png = name.toLowerCase().endsWith('.png');
      final res = await _dio.post<Map<String, dynamic>>(
        '/uploads/images',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(
            bytes,
            filename: name.isEmpty ? 'foto.jpg' : name,
            contentType: DioMediaType('image', png ? 'png' : 'jpeg'),
          ),
        }),
      );
      urls.add(_text(res.data!['url']));
    }
    return urls;
  }

  static bool _isRemote(String source) =>
      source.startsWith('http://') || source.startsWith('https://');

  static Map<String, dynamic> _draft(
    ListingDraft draft,
    List<String> imageUrls,
  ) => {
    'title': draft.title.trim(),
    'description': draft.description.trim(),
    'category': draft.category.name,
    'condition': draft.condition.name,
    'prices': draft.prices
        .map(
          (price) => {
            'period': price.period.name.toUpperCase(),
            'amount': price.amount,
          },
        )
        .toList(),
    'imageUrls': imageUrls,
    'lateFee': draft.lateFeePerDay,
  };

  static Listing _listing(Map<String, dynamic> json) {
    final prices = (json['prices'] as List<dynamic>? ?? const [])
        .map((item) => item as Map<String, dynamic>)
        .map(
          (price) => PriceOption(
            period: _period(price['period']),
            amount: _number(price['amount']),
          ),
        )
        .toList();
    if (prices.isEmpty) {
      prices.add(
        PriceOption(
          period: RentalPeriod.day,
          amount: _number(json['minPrice']),
        ),
      );
    }

    return Listing(
      id: _text(json['id']),
      ownerId: _text(json['ownerId']),
      ownerName: _text(json['ownerName'], 'SRUU'),
      title: _text(json['title']),
      description: _text(json['description']),
      category: _category(json['category']),
      condition: _condition(json['condition']),
      prices: prices,
      imageUrls: (json['imageUrls'] as List<dynamic>? ?? const [])
          .map((url) => url.toString())
          .toList(),
      status: _text(json['status']).toUpperCase() == 'ACTIVE'
          ? ListingStatus.active
          : ListingStatus.paused,
      available: json['available'] as bool? ?? true,
      featured: json['featured'] as bool? ?? false,
      lateFeePerDay: json['lateFee'] == null ? 0 : _number(json['lateFee']),
    );
  }

  static Category _category(Object? value) {
    final target = _normalize(_text(value));
    for (final category in Category.values) {
      if (_normalize(category.name) == target ||
          _normalize(category.label) == target) {
        return category;
      }
    }
    return Category.other;
  }

  static ItemCondition _condition(Object? value) {
    final target = _normalize(_text(value));
    for (final condition in ItemCondition.values) {
      if (_normalize(condition.name) == target ||
          _normalize(condition.label) == target) {
        return condition;
      }
    }
    return ItemCondition.good;
  }

  static RentalPeriod _period(Object? value) {
    final target = _normalize(_text(value));
    for (final period in RentalPeriod.values) {
      if (_normalize(period.name) == target) return period;
    }
    return RentalPeriod.day;
  }

  static double _number(Object? value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

  static String _text(Object? value, [String fallback = '']) =>
      value?.toString() ?? fallback;

  static String _normalize(String value) {
    const accented = 'áéíóúüñ';
    const plain = 'aeiouun';
    var result = value.toLowerCase();
    for (var i = 0; i < accented.length; i++) {
      result = result.replaceAll(accented[i], plain[i]);
    }
    return result.replaceAll(RegExp('[^a-z0-9]'), '');
  }

  static CatalogException _mapError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return const CatalogNetworkError();
      default:
        break;
    }
    final status = error.response?.statusCode;
    if (status == 404) return const CatalogNotFound();
    if (status == 403) return const NotListingOwner();
    if (status == 409) return const ListingHasActiveRentals();
    final data = error.response?.data;
    final message = data is Map<String, dynamic>
        ? data['message'] as String?
        : null;
    return CatalogFailure(
      message ?? 'No pudimos completar la operación del catálogo.',
    );
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }
}
