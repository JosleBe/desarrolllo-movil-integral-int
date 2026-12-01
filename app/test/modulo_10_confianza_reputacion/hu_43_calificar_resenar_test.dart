import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';
import 'package:sruu/features/reviews/data/mock_review_repository.dart';
import 'package:sruu/features/reviews/domain/review_repository.dart';
import 'package:sruu/features/reviews/presentation/providers/review_providers.dart';
import 'package:sruu/features/reviews/presentation/review_form_page.dart';

import '../_support/sruu_test_harness.dart';

/// HU-43 · Calificar y reseñar (tras la devolución).
void main() {
  group('HU-43 Calificar y reseñar', () {
    group('Unitarias', () {
      late Rental finished;
      setUp(() async {
        // r-3: renta FINALIZADA de Usuario Demo sobre un artículo de Laura.
        finished = (await MockRentalRepository().findById('r-3'))!;
      });

      test('el Rentador califica al Vendedor y al artículo', () async {
        final repo = MockReviewRepository();
        final review = await repo.create(
          rental: finished,
          reviewerId: finished.renterId,
          reviewerName: finished.renterName,
          rating: 4,
          comment: '  Muy buen estado ',
        );
        expect(review.sellerId, finished.ownerId);
        expect(review.listingId, finished.listingId);
        expect(review.comment, 'Muy buen estado');
        expect(
          (await repo.listForListing(finished.listingId)).map((r) => r.id),
          contains(review.id),
        );
      });

      test('solo reseña quien completó la renta', () async {
        final repo = MockReviewRepository();
        final active = (await MockRentalRepository().findById('r-0'))!;
        await expectLater(
          repo.create(
            rental: active,
            reviewerId: active.renterId,
            reviewerName: 'C',
            rating: 5,
            comment: 'x',
          ),
          throwsA(isA<ReviewNotAllowed>()),
        );
        await expectLater(
          repo.create(
            rental: finished,
            reviewerId: 'u-otro',
            reviewerName: 'Otro',
            rating: 5,
            comment: 'x',
          ),
          throwsA(isA<ReviewNotAllowed>()),
        );
      });

      test('una reseña por renta y calificación de 1 a 5', () async {
        final repo = MockReviewRepository();
        await expectLater(
          repo.create(
            rental: finished,
            reviewerId: finished.renterId,
            reviewerName: 'D',
            rating: 6,
            comment: 'x',
          ),
          throwsA(isA<InvalidReview>()),
        );
        await repo.create(
          rental: finished,
          reviewerId: finished.renterId,
          reviewerName: 'D',
          rating: 5,
          comment: 'x',
        );
        await expectLater(
          repo.create(
            rental: finished,
            reviewerId: finished.renterId,
            reviewerName: 'D',
            rating: 5,
            comment: 'y',
          ),
          throwsA(isA<DuplicateReview>()),
        );
      });
    });

    group('Integración', () {
      test('la reseña queda ligada a la renta en la app', () async {
        final container = appContainer();
        await signIn(container);
        final rental = await container.read(rentalDetailProvider('r-3').future);

        await container
            .read(reviewActionsProvider)
            .create(rental: rental!, rating: 5, comment: 'Excelente');

        final saved = await container.read(
          reviewForRentalProvider('r-3').future,
        );
        expect(saved!.rating, 5);
        final forSeller = await container.read(
          sellerReviewsProvider('u-laura').future,
        );
        expect(forSeller.map((r) => r.id), contains(saved.id));
      });

      testWidgets('el formulario publica la calificación', (tester) async {
        final container = appContainer();
        late Rental rental;
        await tester.runAsync(() async {
          await signIn(container);
          rental = (await container.read(rentalDetailProvider('r-3').future))!;
        });
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(home: ReviewFormPage(rental: rental)),
          ),
        );
        await settle(tester);

        await tester.tap(find.byTooltip('4 estrellas'));
        await tester.enterText(
          find.widgetWithText(TextField, 'Comentario'),
          'Todo bien',
        );
        final publish = find.byType(FilledButton);
        await tester.ensureVisible(publish);
        await tester.tap(publish);
        await settle(tester);

        final saved = await tester.runAsync(
          () => container.read(reviewRepositoryProvider).findByRental('r-3'),
        );
        expect(saved!.rating, 4);
        expect(saved.comment, 'Todo bien');
      });
    });
  });
}
