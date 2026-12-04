import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/env.dart';
import '../../../../core/network/api_client.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../rentals/domain/rental.dart';
import '../../data/api_review_repository.dart';
import '../../data/mock_review_repository.dart';
import '../../domain/review.dart';
import '../../domain/review_repository.dart';

final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  if (Env.useApi) return ApiReviewRepository(ref.watch(dioProvider));
  return MockReviewRepository();
});

final listingReviewsProvider = FutureProvider.family<List<Review>, String>((
  ref,
  listingId,
) {
  return ref.watch(reviewRepositoryProvider).listForListing(listingId);
});

final sellerReviewsProvider = FutureProvider.family<List<Review>, String>((
  ref,
  sellerId,
) {
  return ref.watch(reviewRepositoryProvider).listForSeller(sellerId);
});

final reviewForRentalProvider = FutureProvider.family<Review?, String>((
  ref,
  rentalId,
) {
  return ref.watch(reviewRepositoryProvider).findByRental(rentalId);
});

final reviewActionsProvider = Provider<ReviewActions>(ReviewActions.new);

class ReviewActions {
  ReviewActions(this._ref);

  final Ref _ref;

  Future<Review> create({
    required Rental rental,
    required int rating,
    required String comment,
  }) async {
    final user = _ref.read(authControllerProvider).user;
    if (user == null) {
      throw const ReviewNotAllowed('Inicia sesión para reseñar');
    }
    final review = await _ref
        .read(reviewRepositoryProvider)
        .create(
          rental: rental,
          reviewerId: user.id,
          reviewerName: user.fullName,
          rating: rating,
          comment: comment,
        );
    _ref.invalidate(listingReviewsProvider(rental.listingId));
    _ref.invalidate(sellerReviewsProvider(rental.ownerId));
    _ref.invalidate(reviewForRentalProvider(rental.id));
    return review;
  }

  Future<Review> reply({
    required String reviewId,
    required String reply,
  }) async {
    final user = _ref.read(authControllerProvider).user;
    if (user == null) {
      throw const ReviewNotAllowed('Inicia sesión para responder');
    }
    final review = await _ref
        .read(reviewRepositoryProvider)
        .reply(reviewId: reviewId, sellerId: user.id, reply: reply);
    _ref.invalidate(listingReviewsProvider(review.listingId));
    _ref.invalidate(sellerReviewsProvider(review.sellerId));
    _ref.invalidate(reviewForRentalProvider(review.rentalId));
    return review;
  }
}
