import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_theme_scope.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../domain/review_repository.dart';

class ReviewFormPage extends ConsumerStatefulWidget {
  const ReviewFormPage({
    required this.rentalId,
    required this.sellerId,
    super.key,
  });

  final String rentalId;
  final String sellerId;

  @override
  ConsumerState<ReviewFormPage> createState() => _ReviewFormPageState();
}

class _ReviewFormPageState extends ConsumerState<ReviewFormPage> {
  final _commentController = TextEditingController();
  int _rating = 0;
  bool _saving = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final permission = ref.watch(canReviewRentalProvider(widget.rentalId));

    return AppThemeScope(
      child: Scaffold(
        appBar: AppBar(title: const Text('Calificar y reseñar')),
        body: AsyncStateView<bool>(
          value: permission,
          onRetry: () =>
              ref.invalidate(canReviewRentalProvider(widget.rentalId)),
          errorMessage: 'No se pudo verificar si puedes calificar esta renta.',
          builder: (context, allowed) {
            if (!allowed) {
              return const EmptyStateView(
                icon: Icons.rate_review_outlined,
                title: 'No puedes calificar esta renta',
                message:
                    'Solo se permite una reseña por renta y únicamente '
                    'después de finalizarla.',
              );
            }
            return _form(context);
          },
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Tu calificación', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var value = 1; value <= 5; value++)
                IconButton(
                  key: ValueKey('rating-$value'),
                  icon: Icon(
                    value <= _rating ? Icons.star : Icons.star_border,
                    color: value <= _rating
                        ? Colors.amber
                        : theme.colorScheme.outline,
                    size: 36,
                  ),
                  tooltip: '$value estrella${value == 1 ? '' : 's'}',
                  onPressed: _saving
                      ? null
                      : () => setState(() => _rating = value),
                ),
            ],
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _commentController,
            enabled: !_saving,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Comentario',
              hintText: 'Cuéntanos cómo fue la renta',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            icon: const Icon(Icons.send_outlined),
            label: Text(_saving ? 'Enviando...' : 'Enviar reseña'),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (_rating == 0) {
      _message('Selecciona una calificación de 1 a 5 estrellas');
      return;
    }
    if (_commentController.text.trim().isEmpty) {
      _message('Escribe un comentario para tu reseña');
      return;
    }

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(submitReviewProvider)(
        rentalId: widget.rentalId,
        sellerId: widget.sellerId,
        rating: _rating,
        comment: _commentController.text,
      );
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Reseña publicada')));
      Navigator.of(context).pop(true);
    } on ReviewException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _message(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _message('No se pudo publicar la reseña. Intenta de nuevo.');
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }
}
