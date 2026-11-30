import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_controller.dart';
import '../../domain/review.dart';
import '../../domain/review_repository.dart';
import '../providers/review_providers.dart';
import 'review_stars.dart';

class ReviewCard extends ConsumerWidget {
  const ReviewCard({required this.review, super.key});

  final Review review;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).user;
    final canReply =
        user != null && user.id == review.sellerId && !review.hasReply;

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
            ] else if (canReply) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _showReplyDialog(context, ref),
                  icon: const Icon(Icons.reply_outlined, size: 18),
                  label: const Text('Responder'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showReplyDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Responder reseña'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (review.comment.isNotEmpty) ...[
              Text(
                '"${review.comment}"',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: controller,
              autofocus: true,
              maxLines: 3,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Tu respuesta',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Publicar respuesta'),
          ),
        ],
      ),
    );
    final text = controller.text;
    controller.dispose();
    if (confirmed != true) return;

    try {
      await ref
          .read(reviewActionsProvider)
          .reply(reviewId: review.id, reply: text);
      messenger.showSnackBar(
        const SnackBar(content: Text('Respuesta publicada')),
      );
    } on ReviewException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo publicar la respuesta')),
      );
    }
  }
}
