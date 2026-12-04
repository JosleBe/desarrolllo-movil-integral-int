import '../../rentals/domain/rental.dart';
import '../../rentals/domain/rental_status.dart';
import 'review.dart';

class UserReputation {
  const UserReputation({
    required this.userId,
    required this.average,
    required this.reviewCount,
    required this.completedRentals,
  });

  final String userId;
  final double average;
  final int reviewCount;
  final int completedRentals;

  bool get hasReviews => reviewCount > 0;

  static UserReputation calculate({
    required String userId,
    required Iterable<Review> reviews,
    required Iterable<Rental> rentals,
  }) {
    final summary = ReviewSummary.fromReviews(reviews);
    final completed = rentals
        .where(
          (rental) =>
              rental.ownerId == userId &&
              rental.status == RentalStatus.finished,
        )
        .length;
    return UserReputation(
      userId: userId,
      average: summary.average,
      reviewCount: summary.count,
      completedRentals: completed,
    );
  }
}
