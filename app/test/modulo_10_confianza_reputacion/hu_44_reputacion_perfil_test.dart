import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/reviews/data/mock_review_repository.dart';
import 'package:sruu/features/reviews/domain/reputation.dart';
import 'package:sruu/features/reviews/domain/review.dart';
import 'package:sruu/features/reviews/presentation/providers/reputation_providers.dart';
import 'package:sruu/features/reviews/presentation/user_profile_page.dart';

import '../_support/sruu_test_harness.dart';

/// HU-44 · Reputación visible en el perfil.
void main() {
  group('HU-44 Reputación visible en el perfil', () {
    group('Unitarias', () {
      test('promedio de calificaciones y conteo', () {
        expect(ReviewSummary.fromReviews(const []).isEmpty, isTrue);
      });

      test('cuenta solo rentas finalizadas como Vendedor', () async {
        final rentals = await MockRentalRepository().listAll();
        final reviews = await MockReviewRepository().listForSeller('u-laura');
        final rep = UserReputation.calculate(
          userId: 'u-laura',
          reviews: reviews,
          rentals: rentals,
        );
        expect(rep.completedRentals, 1);
        expect(rep.reviewCount, reviews.length);
        expect(rep.average, 5);
      });

      test('promedia varias reseñas', () async {
        final repo = MockReviewRepository();
        final pedro = await repo.listForSeller('u-pedro');
        final demo = await repo.listForSeller('u-demo');
        final both = ReviewSummary.fromReviews([...pedro, ...demo]);
        expect(both.count, 2);
        expect(both.average, 4.5);
      });
    });

    group('Integración', () {
      test('el provider combina reseñas y rentas del usuario', () async {
        final container = appContainer();
        await signIn(container);
        final rep = await container.read(
          userReputationProvider('u-laura').future,
        );
        expect(rep.hasReviews, isTrue);
        expect(rep.completedRentals, 1);
      });

      testWidgets('el perfil público muestra promedio y rentas completadas', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: UserProfilePage(userId: 'u-laura', displayName: 'Laura M.'),
            ),
          ),
        );
        await settle(tester);

        expect(find.text('Reputación'), findsOneWidget);
        expect(find.text('Calificación promedio'), findsOneWidget);
        expect(find.text('Rentas completadas'), findsOneWidget);
        expect(find.textContaining('5'), findsWidgets);
      });
    });
  });
}
