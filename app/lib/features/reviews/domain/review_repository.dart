import '../../rentals/domain/rental.dart';
import '../../rentals/domain/rental_status.dart';
import 'review.dart';

sealed class ReviewException implements Exception {
  const ReviewException(this.message);

  final String message;

  @override
  String toString() => 'ReviewException: $message';
}

class ReviewNotAllowed extends ReviewException {
  const ReviewNotAllowed(super.message);
}

class DuplicateReview extends ReviewException {
  const DuplicateReview([
    super.message = 'Ya existe una reseña para esta renta',
  ]);
}

class InvalidReview extends ReviewException {
  const InvalidReview(super.message);
}

abstract interface class ReviewRepository {
  Future<Review> create({
    required Rental rental,
    required String reviewerId,
    required String reviewerName,
    required int rating,
    required String comment,
  });

  Future<List<Review>> listForSeller(String sellerId);

  Future<List<Review>> listForListing(String listingId);

  Future<Review?> findByRental(String rentalId);

  Future<Review?> findById(String reviewId);

  Future<Review> reply({
    required String reviewId,
    required String sellerId,
    required String reply,
  });
}

bool canReviewRental(Rental rental, String reviewerId) {
  return rental.status == RentalStatus.finished &&
      rental.renterId == reviewerId;
}
