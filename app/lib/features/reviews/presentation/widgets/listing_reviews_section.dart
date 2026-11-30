import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/review.dart';
import '../providers/review_providers.dart';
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
              ...items.map((review) => _ReviewCard(review: review)),
          ],
        );
      },
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});

  final Review review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    review.reviewerName,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                ReviewStars(rating: review.rating.toDouble(), size: 16),
              ],
            ),
            if (review.comment.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(review.comment, style: theme.textTheme.bodyMedium),
            ],
            if (review.hasReply) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Respuesta del vendedor',
                      style: theme.textTheme.labelMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(review.sellerReply!),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
