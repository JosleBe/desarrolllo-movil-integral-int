import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/reviews/data/mock_review_repository.dart';
import 'package:sruu/features/reviews/domain/review_repository.dart';
import 'package:sruu/features/reviews/presentation/providers/review_providers.dart';
import 'package:sruu/features/reviews/presentation/widgets/review_card.dart';

import '../_support/sruu_test_harness.dart';

/// HU-45 · Responder reseñas.
void main() {
  group('HU-45 Responder reseñas', () {
    group('Unitarias', () {
      test('el Vendedor responde una sola vez', () async {
        final repo = MockReviewRepository();
        final replied = await repo.reply(
          reviewId: 'rev-seed-3',
          sellerId: 'u-demo',
          reply: ' ¡Gracias! ',
        );
        expect(replied.sellerReply, '¡Gracias!');
        expect(replied.sellerRepliedAt, isNotNull);
        await expectLater(
          repo.reply(reviewId: 'rev-seed-3', sellerId: 'u-demo', reply: 'otra'),
          throwsA(isA<DuplicateReview>()),
        );
      });

      test('solo el Vendedor reseñado responde y no en blanco', () async {
        final repo = MockReviewRepository();
        await expectLater(
          repo.reply(reviewId: 'rev-seed-3', sellerId: 'u-otro', reply: 'x'),
          throwsA(isA<ReviewNotAllowed>()),
        );
        await expectLater(
          repo.reply(reviewId: 'rev-seed-3', sellerId: 'u-demo', reply: '  '),
          throwsA(isA<InvalidReview>()),
        );
      });
    });

    group('Integración', () {
      test('la respuesta es pública en las reseñas del artículo', () async {
        final container = appContainer();
        await signIn(container);
        await container
            .read(reviewActionsProvider)
            .reply(reviewId: 'rev-seed-3', reply: 'Gracias por rentar');

        final reviews = await container.read(
          listingReviewsProvider('l-0').future,
        );
        final review = reviews.firstWhere((r) => r.id == 'rev-seed-3');
        expect(review.sellerReply, 'Gracias por rentar');
      });

      testWidgets('se muestra bajo la original y ya no se ofrece responder', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        final review = await tester.runAsync(
          () => container.read(reviewRepositoryProvider).findById('rev-seed-3'),
        );
        Future<void> pumpCard(dynamic r) => tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(body: ReviewCard(review: r)),
            ),
          ),
        );
        await pumpCard(review);
        await settle(tester);
        expect(find.text('Responder'), findsOneWidget);

        await tester.tap(find.text('Responder'));
        await settle(tester);
        await tester.enterText(
          find.widgetWithText(TextField, 'Tu respuesta'),
          'Gracias',
        );
        await tester.tap(find.text('Publicar respuesta'));
        await settle(tester);

        final updated = await tester.runAsync(
          () => container.read(reviewRepositoryProvider).findById('rev-seed-3'),
        );
        await pumpCard(updated);
        await settle(tester);
        expect(find.text('Respuesta del vendedor'), findsOneWidget);
        expect(find.text('Gracias'), findsOneWidget);
        expect(find.text('Responder'), findsNothing);
      });
    });
  });
}
