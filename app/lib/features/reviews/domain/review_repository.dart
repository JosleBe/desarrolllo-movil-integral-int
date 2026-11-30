import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/auth/presentation/providers/auth_controller.dart';
import '../../../features/auth/presentation/providers/auth_state.dart';
import '../data/mock_review_repository.dart';
import 'review.dart';

sealed class ReviewException implements Exception {
  const ReviewException(this.message);

  final String message;

  @override
  String toString() => 'ReviewException: $message';
}

class AlreadyReviewed extends ReviewException {
  const AlreadyReviewed() : super('Esta renta ya fue calificada');
}

class AlreadyReplied extends ReviewException {
  const AlreadyReplied() : super('Esta reseña ya tiene una respuesta');
}

class InvalidReviewRating extends ReviewException {
  const InvalidReviewRating() : super('La calificación debe estar entre 1 y 5');
}

class InvalidReviewComment extends ReviewException {
  const InvalidReviewComment() : super('Escribe un comentario para tu reseña');
}

class RentalNotReviewable extends ReviewException {
  const RentalNotReviewable()
    : super('Solo puedes calificar rentas finalizadas en las que participaste');
}

class ReviewAuthRequired extends ReviewException {
  const ReviewAuthRequired() : super('Inicia sesión para calificar');
}

abstract interface class ReviewRepository {
  Future<List<Review>> listForSeller(String sellerId);

  Future<List<Review>> listByReviewer(String reviewerId);

  Future<Reputation> reputationFor(String sellerId);

  Future<bool> canReview({
    required String rentalId,
    required String reviewerId,
  });

  Future<Review> submit({
    required String rentalId,
    required String sellerId,
    required String reviewerId,
    required String reviewerName,
    required int rating,
    required String comment,
  });

  Future<Review> reply({required String reviewId, required String reply});
}

typedef SubmitReviewAction =
    Future<Review> Function({
      required String rentalId,
      required String sellerId,
      required int rating,
      required String comment,
    });

typedef ReplyToReviewAction =
    Future<Review> Function({required String reviewId, required String reply});

final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  return MockReviewRepository();
});

final reviewsForSellerProvider = FutureProvider.family<List<Review>, String>((
  ref,
  sellerId,
) {
  return ref.watch(reviewRepositoryProvider).listForSeller(sellerId);
});

final myReviewsProvider = FutureProvider<List<Review>>((ref) {
  final user = ref.watch(authControllerProvider).user;
  if (user == null) return Future.value(const <Review>[]);
  return ref.watch(reviewRepositoryProvider).listByReviewer(user.id);
});

final sellerReputationProvider = FutureProvider.family<Reputation, String>((
  ref,
  sellerId,
) {
  return ref.watch(reviewRepositoryProvider).reputationFor(sellerId);
});

final canReviewRentalProvider = FutureProvider.family<bool, String>((
  ref,
  rentalId,
) async {
  final AuthState auth = ref.watch(authControllerProvider);
  final user = auth.user;
  if (user == null) return false;
  return ref
      .watch(reviewRepositoryProvider)
      .canReview(rentalId: rentalId, reviewerId: user.id);
});

final submitReviewProvider = Provider<SubmitReviewAction>((ref) {
  return ({
    required String rentalId,
    required String sellerId,
    required int rating,
    required String comment,
  }) async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) throw const ReviewAuthRequired();
    final review = await ref
        .read(reviewRepositoryProvider)
        .submit(
          rentalId: rentalId,
          sellerId: sellerId,
          reviewerId: user.id,
          reviewerName: user.fullName,
          rating: rating,
          comment: comment,
        );
    ref.invalidate(reviewsForSellerProvider(sellerId));
    ref.invalidate(sellerReputationProvider(sellerId));
    ref.invalidate(myReviewsProvider);
    ref.invalidate(canReviewRentalProvider(rentalId));
    return review;
  };
});

final replyToReviewProvider = Provider<ReplyToReviewAction>((ref) {
  return ({required String reviewId, required String reply}) async {
    final updated = await ref
        .read(reviewRepositoryProvider)
        .reply(reviewId: reviewId, reply: reply);
    ref.invalidate(reviewsForSellerProvider(updated.sellerId));
    ref.invalidate(sellerReputationProvider(updated.sellerId));
    ref.invalidate(myReviewsProvider);
    return updated;
  };
});
