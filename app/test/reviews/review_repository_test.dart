import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/reviews/data/mock_review_repository.dart';
import 'package:sruu/features/reviews/domain/review.dart';
import 'package:sruu/features/reviews/domain/review_repository.dart';

void main() {
  late MockReviewRepository repository;

  setUp(() => repository = MockReviewRepository());

  Future<Review> submitRental(String rentalId, String sellerId) {
    return repository.submit(
      rentalId: rentalId,
      sellerId: sellerId,
      reviewerId: 'u-demo',
      reviewerName: 'Usuario Demo',
      rating: 5,
      comment: 'Excelente renta',
    );
  }

  test('permite una sola reseña por renta', () async {
    final before = await repository.listForSeller('u-demo');
    final created = await submitRental('r-libre-1', 'u-demo');

    expect(created.rentalId, 'r-libre-1');
    final after = await repository.listForSeller('u-demo');
    expect(after.length, before.length + 1);
    expect(
      submitRental('r-libre-1', 'u-demo'),
      throwsA(isA<AlreadyReviewed>()),
    );
  });

  test('impide calificar rentas ajenas o no finalizadas', () async {
    expect(
      repository.submit(
        rentalId: 'r-seed-5',
        sellerId: 'u-laura',
        reviewerId: 'u-demo',
        reviewerName: 'Usuario Demo',
        rating: 5,
        comment: 'Renta en curso',
      ),
      throwsA(isA<RentalNotReviewable>()),
    );
    expect(
      await repository.canReview(rentalId: 'r-seed-4', reviewerId: 'u-demo'),
      isTrue,
    );
    expect(
      await repository.canReview(rentalId: 'r-seed-1', reviewerId: 'u-demo'),
      isFalse,
    );
  });

  test('permite una sola respuesta por reseña', () async {
    final replied = await repository.reply(
      reviewId: 'rv-2',
      reply: 'Gracias por opinar',
    );

    expect(replied.reply, 'Gracias por opinar');
    expect(replied.hasReply, isTrue);
    expect(
      repository.reply(reviewId: 'rv-2', reply: 'Otra respuesta'),
      throwsA(isA<AlreadyReplied>()),
    );
    expect(
      repository.reply(reviewId: 'rv-0', reply: 'Duplicada'),
      throwsA(isA<AlreadyReplied>()),
    );
  });

  test('calcula reputación con promedio y rentas completadas', () async {
    final initial = await repository.reputationFor('u-demo');

    expect(initial.ratingCount, 2);
    expect(initial.average, 4.5);
    expect(initial.completedRentals, 3);

    await submitRental('r-libre-2', 'u-demo');
    final updated = await repository.reputationFor('u-demo');

    expect(updated.ratingCount, 3);
    expect(updated.average, 4.7);

    final empty = await repository.reputationFor('u-sin-resenas');
    expect(empty.ratingCount, 0);
    expect(empty.average, 0);
  });
}
