import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/widgets/async_state_views.dart';
import '../../admin/presentation/incidence_form_page.dart';
import '../../catalog/presentation/price_format.dart';
import '../../chat/domain/chat_conversation.dart';
import '../../chat/presentation/providers/chat_providers.dart';
import '../domain/rental.dart';
import '../domain/rental_repository.dart';
import '../domain/rental_status.dart';
import 'providers/rental_actions.dart';
import 'providers/rentals_providers.dart';
import 'widgets/rental_widgets.dart';

/// Rentas de los artículos del Vendedor con filtro por estado (HU-12),
/// aprobación o rechazo de solicitudes (HU-38) y cancelación de rentas
/// pagadas con saldo a favor para el Rentador (HU-40).
///
/// Con [readOnly] solo se consultan (perfil restringido, HU-04/05).
class MyRentalsPage extends ConsumerWidget {
  const MyRentalsPage({this.readOnly = false, super.key});

  final bool readOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rentals = ref.watch(sellerRentalsProvider);
    final filter = ref.watch(rentalFilterProvider);

    const options = <RentalStatus>[
      RentalStatus.pendingApproval,
      RentalStatus.approved,
      RentalStatus.confirmed,
      RentalStatus.inReception,
      RentalStatus.onRent,
      RentalStatus.returned,
      RentalStatus.finished,
      RentalStatus.rejected,
      RentalStatus.cancelled,
      RentalStatus.incident,
    ];

    final body = Column(
      children: [
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            children: [
              ChoiceChip(
                label: const Text('Todas'),
                selected: filter == null,
                showCheckmark: false,
                onSelected: (_) =>
                    ref.read(rentalFilterProvider.notifier).set(null),
              ),
              const SizedBox(width: 8),
              for (final status in options)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(status.label),
                    selected: filter == status,
                    showCheckmark: false,
                    onSelected: (_) =>
                        ref.read(rentalFilterProvider.notifier).set(status),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: AsyncContentView<List<Rental>>(
            value: rentals,
            onRetry: () => ref.invalidate(sellerRentalsProvider),
            isEmpty: (items) => items.isEmpty,
            emptyIcon: Icons.receipt_long_outlined,
            emptyTitle: 'Sin rentas',
            emptyMessage: 'No hay rentas con ese estado.',
            builder: (items) => ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) =>
                  _SellerRentalCard(rental: items[index], readOnly: readOnly),
            ),
          ),
        ),
      ],
    );

    if (!readOnly) return Scaffold(body: body);
    return Scaffold(
      appBar: AppBar(title: const Text('Solicitudes recibidas')),
      body: body,
    );
  }
}

class _SellerRentalCard extends ConsumerWidget {
  const _SellerRentalCard({required this.rental, required this.readOnly});

  final Rental rental;
  final bool readOnly;

  /// Pagada pero aún no entregada: el Vendedor puede cancelar (HU-40).
  bool get _canCancelPaid =>
      rental.payment != null &&
      const {
        RentalStatus.paid,
        RentalStatus.confirmed,
        RentalStatus.inReception,
      }.contains(rental.status);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isPending = rental.isPendingApproval || rental.isRequested;

    return Card(
      child: InkWell(
        onTap: () => context.push(AppRoutes.rentalDetail(rental.id)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    child: Text(
                      rental.renterName.isEmpty
                          ? '?'
                          : rental.renterName[0].toUpperCase(),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rental.listingTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          'Rentador: ${rental.renterName}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(child: StatusPill(status: rental.status)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${formatDateTime(rental.startDate)} → '
                      '${formatDateTime(rental.endDate)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  Text(
                    PriceFormat.money(rental.amount),
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
              if (rental.status == RentalStatus.onRent) ...[
                const SizedBox(height: 10),
                DueBadge(rental: rental),
              ],
              if (rental.rejectionReason != null &&
                  rental.rejectionReason!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Motivo: ${rental.rejectionReason}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.error,
                  ),
                ),
              ],
              if (!readOnly) ...[
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (isPending) ...[
                      FilledButton.icon(
                        onPressed: () => _approve(context, ref),
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Aprobar'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: scheme.error,
                        ),
                        onPressed: () => _showRejectDialog(context, ref),
                        icon: const Icon(Icons.close, size: 18),
                        label: const Text('Rechazar'),
                      ),
                    ],
                    if (chatAllowedFor(rental.status))
                      OutlinedButton.icon(
                        onPressed: () => _openChat(context, ref),
                        icon: const Icon(Icons.chat_bubble_outline, size: 18),
                        label: const Text('Chat'),
                      ),
                    if (_canCancelPaid)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: scheme.error,
                        ),
                        onPressed: () => _cancelPaid(context, ref),
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        label: const Text('Cancelar renta'),
                      ),
                    if (rental.payment != null &&
                        rental.status != RentalStatus.cancelled &&
                        rental.status != RentalStatus.finished &&
                        rental.status != RentalStatus.incident)
                      TextButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => IncidenceFormPage(
                              rentalId: rental.id,
                              rentalTitle: rental.listingTitle,
                            ),
                          ),
                        ),
                        icon: const Icon(
                          Icons.report_problem_outlined,
                          size: 18,
                        ),
                        label: const Text('Reportar problema'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openChat(BuildContext context, WidgetRef ref) async {
    try {
      final chat = await ref.read(chatActionsProvider).open(rental);
      if (!context.mounted) return;
      context.push(AppRoutes.chat(chat.id), extra: chat);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo abrir el chat: $e')));
      }
    }
  }

  Future<void> _approve(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(rentalActionsProvider).approve(rental.id);
      messenger.showSnackBar(
        const SnackBar(content: Text('Solicitud aprobada con éxito')),
      );
    } on RentalException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _cancelPaid(BuildContext context, WidgetRef ref) async {
    final reasonController = TextEditingController();
    final paid = rental.payment!.amount;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancelar renta pagada'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${rental.renterName} recibirá ${PriceFormat.money(paid)} '
              'como saldo a favor y su boleto QR quedará invalidado.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancelar renta'),
          ),
        ],
      ),
    );
    final reason = reasonController.text.trim();
    reasonController.dispose();
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(rentalActionsProvider)
          .cancelBySeller(
            rental.id,
            paid,
            reason: reason.isEmpty ? null : reason,
          );
      messenger.showSnackBar(
        const SnackBar(content: Text('Renta cancelada. Saldo acreditado.')),
      );
    } on RentalException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _showRejectDialog(BuildContext context, WidgetRef ref) async {
    final reasonController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rechazar solicitud'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('¿Deseas indicar un motivo opcional para el Rentador?'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Motivo de rechazo (opcional)',
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirmar rechazo'),
          ),
        ],
      ),
    );

    final reason = reasonController.text.trim();
    reasonController.dispose();
    if (result != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(rentalActionsProvider).reject(rental.id, reason: reason);
      messenger.showSnackBar(
        const SnackBar(content: Text('Solicitud rechazada')),
      );
    } on RentalException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}
