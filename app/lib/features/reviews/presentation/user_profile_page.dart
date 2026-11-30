import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/reputation.dart';
import '../domain/review.dart';
import 'providers/reputation_providers.dart';
import 'providers/review_providers.dart';
import 'widgets/review_stars.dart';

class UserProfilePage extends ConsumerWidget {
  const UserProfilePage({required this.userId, this.displayName, super.key});

  final String userId;
  final String? displayName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reputation = ref.watch(userReputationProvider(userId));
    final reviews = ref.watch(sellerReviewsProvider(userId));
    final name = displayName ?? 'Usuario';

    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: reputation.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(
          child: Text('No pudimos cargar la reputación de este usuario.'),
        ),
        data: (value) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Header(name: name, reputation: value),
            const SizedBox(height: 16),
            _ReputationCard(reputation: value),
            const SizedBox(height: 24),
            Text('Reseñas', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            reviews.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (_, _) => const Text('No pudimos cargar las reseñas.'),
              data: (items) {
                if (items.isEmpty) {
                  return const Text('Este usuario aún no tiene reseñas.');
                }
                return Column(
                  children: items
                      .map((review) => _ReviewTile(review: review))
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.name, required this.reputation});

  final String name;
  final UserReputation reputation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        CircleAvatar(
          radius: 32,
          child: Text(
            name.trim().isEmpty
                ? '?'
                : name.trim().substring(0, 1).toUpperCase(),
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              if (reputation.hasReviews)
                Row(
                  children: [
                    ReviewStars(rating: reputation.average, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      '${reputation.average.toStringAsFixed(1)} de 5',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                )
              else
                Text(
                  'Sin calificaciones todavía',
                  style: theme.textTheme.bodyMedium,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReputationCard extends StatelessWidget {
  const _ReputationCard({required this.reputation});

  final UserReputation reputation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Reputación', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    icon: Icons.star_rounded,
                    label: 'Calificación promedio',
                    value: reputation.hasReviews
                        ? reputation.average.toStringAsFixed(1)
                        : '—',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Metric(
                    icon: Icons.receipt_long_outlined,
                    label: 'Rentas completadas',
                    value: '${reputation.completedRentals}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Basada en ${reputation.reviewCount} '
              '${reputation.reviewCount == 1 ? 'reseña' : 'reseñas'}.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: theme.colorScheme.primary),
        const SizedBox(height: 4),
        Text(value, style: theme.textTheme.headlineSmall),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});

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
              Text(review.comment),
            ],
            if (review.hasReply) ...[
              const SizedBox(height: 8),
              Text(
                'Respuesta del vendedor: ${review.sellerReply}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
