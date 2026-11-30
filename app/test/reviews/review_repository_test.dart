import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/rentals/domain/rental.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/reviews/data/mock_review_repository.dart';
import 'package:sruu/features/reviews/domain/review.dart';
import 'package:sruu/features/reviews/domain/review_repository.dart';

void main() {
  late MockReviewRepository repository;

  setUp(() => repository = MockReviewRepository());

  Rental rental({
    String id = 'r-test',
    String renterId = 'u-renter',
    RentalStatus status = RentalStatus.finished,
  }) {
    final now = DateTime(2026, 11, 20);
    return Rental(
      id: id,
      listingId: 'l-test',
      listingTitle: 'Artículo de prueba',
      renterId: renterId,
      renterName: 'Rentador',
      ownerId: 'u-seller',
      ownerName: 'Vendedor',
      period: RentalPeriod.day,
      startDate: now.subtract(const Duration(days: 5)),
      endDate: now.subtract(const Duration(days: 3)),
      amount: 50,
      status: status,
    );
  }

  group('HU-43 calificar y reseñar', () {
    test('crea una reseña para una renta finalizada del rentador', () async {
      final review = await repository.create(
        rental: rental(),
        reviewerId: 'u-renter',
        reviewerName: 'Rentador',
        rating: 5,
        comment: '  Excelente  ',
      );

      expect(review.rating, 5);
      expect(review.comment, 'Excelente');
      expect(review.rentalId, 'r-test');
      expect(review.sellerId, 'u-seller');
      expect(await repository.findByRental('r-test'), review);
    });

    test('solo permite una reseña por renta', () async {
      await repository.create(
        rental: rental(),
        reviewerId: 'u-renter',
        reviewerName: 'Rentador',
        rating: 5,
        comment: 'Primera',
      );

      expect(
        () => repository.create(
          rental: rental(),
          reviewerId: 'u-renter',
          reviewerName: 'Rentador',
          rating: 4,
          comment: 'Segunda',
        ),
        throwsA(isA<DuplicateReview>()),
      );
    });

    test('rechaza rentas que no están finalizadas', () async {
      expect(
        () => repository.create(
          rental: rental(status: RentalStatus.onRent),
          reviewerId: 'u-renter',
          reviewerName: 'Rentador',
          rating: 5,
          comment: 'Muy pronto',
        ),
        throwsA(isA<ReviewNotAllowed>()),
      );
    });

    test('rechaza a quien no completó la renta', () async {
      expect(
        () => repository.create(
          rental: rental(),
          reviewerId: 'u-intruso',
          reviewerName: 'Intruso',
          rating: 5,
          comment: 'No participé',
        ),
        throwsA(isA<ReviewNotAllowed>()),
      );
    });

    test('valida el rango de calificación', () async {
      expect(
        () => repository.create(
          rental: rental(),
          reviewerId: 'u-renter',
          reviewerName: 'Rentador',
          rating: 6,
          comment: 'Fuera de rango',
        ),
        throwsA(isA<InvalidReview>()),
      );
    });

    test('lista reseñas por vendedor y por publicación', () async {
      final sellerReviews = await repository.listForSeller('u-laura');
      final listingReviews = await repository.listForListing('l-1');

      expect(sellerReviews, isNotEmpty);
      expect(sellerReviews.every((r) => r.sellerId == 'u-laura'), isTrue);
      expect(listingReviews, isNotEmpty);
      expect(listingReviews.every((r) => r.listingId == 'l-1'), isTrue);
    });

    test('HU-45 el vendedor responde una sola vez bajo la reseña', () async {
      final updated = await repository.reply(
        reviewId: 'rev-seed-1',
        sellerId: 'u-laura',
        reply: '  Gracias por tu comentario  ',
      );

      expect(updated.sellerReply, 'Gracias por tu comentario');
      expect(updated.hasReply, isTrue);
      expect(
        () => repository.reply(
          reviewId: 'rev-seed-1',
          sellerId: 'u-laura',
          reply: 'Segunda respuesta',
        ),
        throwsA(isA<DuplicateReview>()),
      );
    });

    test('HU-45 solo el vendedor de la reseña puede responder', () async {
      expect(
        () => repository.reply(
          reviewId: 'rev-seed-1',
          sellerId: 'u-pedro',
          reply: 'No soy el vendedor',
        ),
        throwsA(isA<ReviewNotAllowed>()),
      );
    });

    test('HU-45 rechaza una respuesta vacía', () async {
      expect(
        () => repository.reply(
          reviewId: 'rev-seed-2',
          sellerId: 'u-pedro',
          reply: '   ',
        ),
        throwsA(isA<InvalidReview>()),
      );
    });

    test('calcula promedio y número de reseñas', () {
      final summary = ReviewSummary.fromReviews([
        Review(
          id: 'a',
          rentalId: 'r1',
          listingId: 'l1',
          listingTitle: 'Uno',
          sellerId: 's',
          sellerName: 'S',
          reviewerId: 'r',
          reviewerName: 'R',
          rating: 5,
          comment: '',
          createdAt: DateTime(2026),
        ),
        Review(
          id: 'b',
          rentalId: 'r2',
          listingId: 'l1',
          listingTitle: 'Uno',
          sellerId: 's',
          sellerName: 'S',
          reviewerId: 'r',
          reviewerName: 'R',
          rating: 3,
          comment: '',
          createdAt: DateTime(2026),
        ),
      ]);

      expect(summary.count, 2);
      expect(summary.average, 4);
      expect(ReviewSummary.fromReviews(const []).isEmpty, isTrue);
    });
  });
}
