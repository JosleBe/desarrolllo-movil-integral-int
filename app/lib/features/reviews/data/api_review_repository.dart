import 'package:dio/dio.dart';

import '../../../core/network/api_json.dart';
import '../../rentals/domain/rental.dart';
import '../domain/review.dart';
import '../domain/review_repository.dart';

/// Reseñas en el servidor (HU-43 a HU-45): una por renta finalizada, una
/// respuesta por reseña; las reglas las aplica el servidor.
class ApiReviewRepository implements ReviewRepository {
  ApiReviewRepository(this._dio);

  final Dio _dio;

  /// Reseñas ya vistas, para resolver [findById] sin otra consulta.
  final Map<String, Review> _seen = {};

  @override
  Future<Review> create({
    required Rental rental,
    required String reviewerId,
    required String reviewerName,
    required int rating,
    required String comment,
  }) => _guard(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/reviews',
      data: {'rentalId': rental.id, 'rating': rating, 'comment': comment.trim()},
    );
    return _remember(res.data!);
  });

  @override
  Future<List<Review>> listForSeller(String sellerId) =>
      _list('/users/$sellerId/reviews');

  @override
  Future<List<Review>> listForListing(String listingId) =>
      _list('/listings/$listingId/reviews');

  @override
  Future<Review?> findByRental(String rentalId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/rentals/$rentalId/review',
      );
      return _remember(res.data!);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw _mapError(e);
    }
  }

  @override
  Future<Review?> findById(String reviewId) async => _seen[reviewId];

  @override
  Future<Review> reply({
    required String reviewId,
    required String sellerId,
    required String reply,
  }) => _guard(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/reviews/$reviewId/reply',
      data: {'body': reply.trim()},
    );
    return _remember(res.data!);
  });

  Future<List<Review>> _list(String path) => _guard(() async {
    final res = await _dio.get<List<dynamic>>(path);
    return ApiJson.list(res.data).map(_remember).toList();
  });

  Review _remember(Map<String, dynamic> json) {
    final review = reviewFromJson(json);
    _seen[review.id] = review;
    return review;
  }

  static Review reviewFromJson(Map<String, dynamic> json) => Review(
    id: ApiJson.text(json['id']),
    rentalId: ApiJson.text(json['rentalId']),
    listingId: ApiJson.text(json['listingId']),
    listingTitle: ApiJson.text(json['listingTitle'], 'Artículo'),
    sellerId: ApiJson.text(json['sellerId']),
    sellerName: ApiJson.text(json['sellerName'], 'Vendedor'),
    reviewerId: ApiJson.text(json['reviewerId']),
    reviewerName: ApiJson.text(json['reviewerName'], 'Usuario'),
    rating: ApiJson.integer(json['rating']),
    comment: ApiJson.text(json['comment']),
    createdAt: ApiJson.date(json['createdAt']) ?? DateTime.now(),
    sellerReply: ApiJson.textOrNull(json['reply']),
    sellerRepliedAt: ApiJson.date(json['repliedAt']),
  );

  static ReviewException _mapError(DioException e) {
    if (ApiJson.isNetwork(e)) return const InvalidReview(ApiJson.networkMessage);
    final message = ApiJson.errorMessage(e) ?? 'No pudimos guardar la reseña.';
    return switch (ApiJson.errorCode(e)) {
      'REVIEW_ALREADY_EXISTS' || 'REPLY_ALREADY_EXISTS' => DuplicateReview(message),
      'FORBIDDEN' || 'RENTAL_NOT_COMPLETED' => ReviewNotAllowed(message),
      _ => InvalidReview(message),
    };
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }
}
