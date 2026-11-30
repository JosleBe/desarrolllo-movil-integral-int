import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/rentals/domain/rental.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/reviews/domain/reputation.dart';
import 'package:sruu/features/reviews/domain/review.dart';

void main() {
  Rental rental({
    String id = 'r-1',
    String ownerId = 'u-seller',
    RentalStatus status = RentalStatus.finished,
  }) {
    return Rental(
      id: id,
      listingId: 'l-1',
      listingTitle: 'Artículo',
      renterId: 'u-renter',
      renterName: 'Rentador',
      ownerId: ownerId,
      ownerName: 'Vendedor',
      period: RentalPeriod.day,
      startDate: DateTime(2026, 11, 1),
      endDate: DateTime(2026, 11, 2),
      amount: 50,
      status: status,
    );
  }

  Review review({
    required String id,
    required int rating,
    String sellerId = 'u-seller',
  }) {
    return Review(
      id: id,
      rentalId: 'r-$id',
      listingId: 'l-1',
      listingTitle: 'Artículo',
      sellerId: sellerId,
      sellerName: 'Vendedor',
      reviewerId: 'u-renter',
      reviewerName: 'Rentador',
      rating: rating,
      comment: 'Comentario',
      createdAt: DateTime(2026, 11, 3),
    );
  }

  test('HU-44 calcula promedio y rentas completadas del vendedor', () {
    final reputation = UserReputation.calculate(
      userId: 'u-seller',
      reviews: [
        review(id: 'a', rating: 5),
        review(id: 'b', rating: 4),
      ],
      rentals: [
        rental(id: 'r-1'),
        rental(id: 'r-2'),
        rental(id: 'r-3', status: RentalStatus.onRent),
        rental(id: 'r-4', ownerId: 'u-otro'),
      ],
    );

    expect(reputation.average, 4.5);
    expect(reputation.reviewCount, 2);
    expect(reputation.completedRentals, 2);
    expect(reputation.hasReviews, isTrue);
  });

  test('HU-44 devuelve reputación vacía sin reseñas ni rentas', () {
    final reputation = UserReputation.calculate(
      userId: 'u-sin-datos',
      reviews: const [],
      rentals: const [],
    );

    expect(reputation.average, 0);
    expect(reputation.reviewCount, 0);
    expect(reputation.completedRentals, 0);
    expect(reputation.hasReviews, isFalse);
  });
}
