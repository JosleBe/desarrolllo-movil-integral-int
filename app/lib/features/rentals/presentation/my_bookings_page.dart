import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/widgets/async_state_views.dart';
import '../../admin/presentation/incidence_form_page.dart';
import '../../catalog/presentation/price_format.dart';
import '../../chat/domain/chat_conversation.dart';
import '../../chat/presentation/providers/chat_providers.dart';
import '../../reviews/presentation/review_form_page.dart';
import '../domain/rental.dart';
import '../domain/rental_repository.dart';
import '../domain/rental_status.dart';
import 'payment_page.dart';
import 'providers/rental_actions.dart';
import 'providers/rentals_providers.dart';
import 'ticket_page.dart';
import 'widgets/rental_widgets.dart';

/// Estados que se consideran "en curso" para el Rentador.
const _activeStatuses = {
  RentalStatus.pendingApproval,
  RentalStatus.approved,
  RentalStatus.requested,
  RentalStatus.paid,
  RentalStatus.confirmed,
  RentalStatus.inReception,
  RentalStatus.delivered,
  RentalStatus.onRent,
  RentalStatus.incident,
};

/// Rentas del Rentador con acciones según el estado (HU-14/15/16/38/39).
///
/// Con [readOnly] solo se consultan (perfil restringido, HU-04/05).
class MyBookingsPage extends ConsumerWidget {
  const MyBookingsPage({this.readOnly = false, super.key});

  final bool readOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rentals = ref.watch(myRentalsProvider);

    Widget list(List<Rental> items, String emptyMessage) {
      if (items.isEmpty) {
        return AppEmptyView(
          icon: Icons.shopping_bag_outlined,
          title: 'Nada por aquí',
          message: emptyMessage,
        );
      }
      return RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myRentalsProvider);
          await ref.read(myRentalsProvider.future);
        },
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) =>
              _BookingCard(rental: items[index], readOnly: readOnly),
        ),
      );
    }

    final body = AsyncContentView<List<Rental>>(
      value: rentals,
      onRetry: () => ref.invalidate(myRentalsProvider),
      builder: (items) {
        final active = items
            .where((r) => _activeStatuses.contains(r.status))
            .toList();
        final past = items
            .where((r) => !_activeStatuses.contains(r.status))
            .toList();
        return DefaultTabController(
          length: 2,
          child: Column(
            children: [
              TabBar(
                tabs: [
                  Tab(text: 'En curso (${active.length})'),
                  Tab(text: 'Historial (${past.length})'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    list(
                      active,
                      'Aún no tienes solicitudes. Explora el catálogo y '
                      'solicita la renta de un útil.',
                    ),
                    list(past, 'Tus rentas terminadas aparecerán aquí.'),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );

    // Dentro del shell no lleva barra propia; desde el perfil sí.
    if (!readOnly) return Scaffold(body: body);
    return Scaffold(
      appBar: AppBar(title: const Text('Mis solicitudes de renta')),
      body: body,
    );
  }
}

class _BookingCard extends ConsumerWidget {
  const _BookingCard({required this.rental, required this.readOnly});

  final Rental rental;
  final bool readOnly;

  bool get _canReportIncidence => const {
    RentalStatus.confirmed,
    RentalStatus.inReception,
    RentalStatus.onRent,
    RentalStatus.returned,
  }.contains(rental.status);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rental.listingTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${rental.ownerName} · ${rental.period.label}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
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
              ..._callouts(context),
              if (!readOnly) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _actions(context, ref),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _callouts(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget box(IconData icon, String text, Color bg, Color fg) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
              Expanded(
                child: Text(text, style: TextStyle(fontSize: 13, color: fg)),
              ),
            ],
          ),
        ),
      ),
    );

    if (rental.isPendingApproval || rental.isRequested) {
      return [
        box(
          Icons.hourglass_top_rounded,
          'Esperando aprobación del vendedor para habilitar el pago.',
          scheme.surfaceContainerHigh,
          scheme.onSurface,
        ),
      ];
    }
    if (rental.isApproved) {
      return [
        box(
          Icons.thumb_up_alt_outlined,
          'Solicitud aprobada. Ya puedes pagar.',
          scheme.primaryContainer,
          scheme.onPrimaryContainer,
        ),
      ];
    }
    if (rental.isRejected) {
      final reason = rental.rejectionReason;
      return [
        box(
          Icons.block_rounded,
          reason == null || reason.isEmpty
              ? 'Solicitud rechazada.'
              : 'Solicitud rechazada. Motivo: $reason',
          scheme.errorContainer,
          scheme.onErrorContainer,
        ),
      ];
    }
    return const [];
  }

  List<Widget> _actions(BuildContext context, WidgetRef ref) {
    return [
      if (rental.canPay)
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PaymentPage(rental: rental),
            ),
          ),
          icon: const Icon(Icons.payment, size: 18),
          label: const Text('Pagar'),
        ),
      if (rental.activeTicket != null &&
          rental.activeTicket!.isValidAt(DateTime.now()))
        FilledButton.tonalIcon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TicketPage(rentalId: rental.id),
            ),
          ),
          icon: const Icon(Icons.qr_code_2_rounded, size: 18),
          label: const Text('Ver boleto'),
        ),
      if (chatAllowedFor(rental.status))
        OutlinedButton.icon(
          onPressed: () => _openChat(context, ref),
          icon: const Icon(Icons.chat_bubble_outline, size: 18),
          label: const Text('Chat'),
        ),
      if (rental.isReturned)
        FilledButton.tonalIcon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ReviewFormPage(rental: rental),
            ),
          ),
          icon: const Icon(Icons.star_outline, size: 18),
          label: const Text('Calificar'),
        ),
      if (_canReportIncidence)
        TextButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => IncidenceFormPage(
                rentalId: rental.id,
                rentalTitle: rental.listingTitle,
              ),
            ),
          ),
          icon: const Icon(Icons.report_problem_outlined, size: 18),
          label: const Text('Reportar problema'),
        ),
      if (rental.canCancel)
        TextButton.icon(
          onPressed: () => _cancel(context, ref),
          icon: const Icon(Icons.close, size: 18),
          label: const Text('Cancelar'),
        ),
    ];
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

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancelar solicitud'),
        content: const Text(
          '¿Seguro que quieres cancelar? El artículo volverá a estar '
          'disponible para esas fechas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sí, cancelar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(rentalActionsProvider).cancel(rental.id);
      messenger.showSnackBar(
        const SnackBar(content: Text('Solicitud cancelada')),
      );
    } on RentalException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}
