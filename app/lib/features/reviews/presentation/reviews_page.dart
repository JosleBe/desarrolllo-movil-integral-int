import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_theme_scope.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../domain/review.dart';
import '../domain/review_repository.dart';

class ReviewsPage extends ConsumerWidget {
  const ReviewsPage({required this.sellerId, super.key});

  final String sellerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reputation = ref.watch(sellerReputationProvider(sellerId));
    final reviews = ref.watch(reviewsForSellerProvider(sellerId));
    final currentUserId = ref.watch(authControllerProvider).user?.id;

    return AppThemeScope(
      child: Scaffold(
        appBar: AppBar(title: const Text('Reseñas')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AsyncStateView<Reputation>(
              value: reputation,
              onRetry: () => ref.invalidate(sellerReputationProvider(sellerId)),
              builder: (context, data) => _ReputationHeader(reputation: data),
            ),
            const SizedBox(height: 16),
            Text(
              'Opiniones de los rentadores',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            AsyncStateView<List<Review>>(
              value: reviews,
              onRetry: () => ref.invalidate(reviewsForSellerProvider(sellerId)),
              emptyMessage: 'Este usuario aún no tiene reseñas.',
              builder: (context, items) => ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) => _ReviewCard(
                  review: items[index],
                  canReply: currentUserId == sellerId,
                  onReply: () => _showReplyDialog(context, ref, items[index]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReplyDialog(
    BuildContext context,
    WidgetRef ref,
    Review review,
  ) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Responder reseña'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Tu respuesta',
            hintText: 'Escribe una respuesta pública',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Publicar'),
          ),
        ],
      ),
    );
    if (confirmed != true || controller.text.trim().isEmpty) return;
    try {
      await ref.read(replyToReviewProvider)(
        reviewId: review.id,
        reply: controller.text,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Respuesta publicada')));
    } on ReviewException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    }
  }
}

class _ReputationHeader extends StatelessWidget {
  const _ReputationHeader({required this.reputation});

  final Reputation reputation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(
              Icons.star_rounded,
              size: 48,
              color: scheme.onPrimaryContainer,
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reputation.ratingCount == 0
                      ? 'Sin calificaciones'
                      : reputation.average.toStringAsFixed(1),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${reputation.ratingCount} reseñas · '
                  '${reputation.completedRentals} rentas completadas',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.review,
    required this.canReply,
    required this.onReply,
  });

  final Review review;
  final bool canReply;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(child: Text(review.reviewerName.substring(0, 1))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        review.reviewerName,
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        '${review.createdAt.day}/${review.createdAt.month}/'
                        '${review.createdAt.year}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(
                  '★' * review.rating + '☆' * (5 - review.rating),
                  style: TextStyle(
                    color: Colors.amber.shade700,
                    fontSize: 18,
                    letterSpacing: 2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(review.comment, style: theme.textTheme.bodyMedium),
            if (review.hasReply) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Respuesta: ${review.reply}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ] else if (canReply)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onReply,
                  icon: const Icon(Icons.reply_outlined),
                  label: const Text('Responder'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
