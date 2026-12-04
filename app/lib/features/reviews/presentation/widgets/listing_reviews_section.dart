import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/review.dart';
import '../providers/review_providers.dart';
import 'review_card.dart';
import 'review_stars.dart';

class ListingReviewsSection extends ConsumerWidget {
  const ListingReviewsSection({required this.listingId, super.key});

  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = ref.watch(listingReviewsProvider(listingId));
    final theme = Theme.of(context);

    return reviews.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => const Text('No pudimos cargar las reseñas.'),
      data: (items) {
        final summary = ReviewSummary.fromReviews(items);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Reseñas', style: theme.textTheme.titleMedium),
                const Spacer(),
                if (!summary.isEmpty) ...[
                  ReviewStars(rating: summary.average, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    '${summary.average.toStringAsFixed(1)} '
                    '(${summary.count})',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            if (items.isEmpty)
              const Text('Aún no hay reseñas para este artículo.')
            else
              ...items.map((review) => ReviewCard(review: review)),
          ],
        );
      },
    );
  }
}
