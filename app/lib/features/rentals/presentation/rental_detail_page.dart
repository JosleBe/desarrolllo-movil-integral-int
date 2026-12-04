import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_state_views.dart';
import '../../../core/widgets/text_input_dialog.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../../catalog/presentation/price_format.dart';
import '../domain/late_fee.dart';
import '../domain/rental.dart';
import '../domain/rental_repository.dart';
import 'payment_page.dart';
import 'providers/rental_actions.dart';
import 'providers/rentals_providers.dart';
import 'ticket_page.dart';
import 'widgets/rental_widgets.dart';

/// Detalle de una renta (HU-12, HU-23, HU-39, HU-40, HU-52).
///
/// Se abre desde los avisos y desde las listas de rentas. Muestra montos,
/// cargo por retraso, saldo aplicado, el indicador de vencimiento y el
/// historial completo de estados.
class RentalDetailPage extends ConsumerWidget {
  const RentalDetailPage({required this.rentalId, super.key});

  final String rentalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rental = ref.watch(rentalDetailProvider(rentalId));
    final userId = ref.watch(authControllerProvider).user?.id;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de renta')),
      body: AsyncContentView<Rental?>(
        value: rental,
        onRetry: () => ref.invalidate(rentalDetailProvider(rentalId)),
        isEmpty: (value) => value == null,
        emptyTitle: 'Renta no encontrada',
        emptyMessage: 'Esta renta ya no está disponible.',
        emptyIcon: Icons.receipt_long_outlined,
        builder: (value) {
          final data = value!;
          final isRenter = userId == data.renterId;
          final isOwner = userId == data.ownerId;
          final isPending = data.isPendingApproval || data.isRequested;
          final lateFee = data.returnedAt != null
              ? data.lateFee
              : LateFeeCalculator.calculate(
                  dueAt: data.dueAt,
                  returnedAt: DateTime.now(),
                  dailyFee: data.lateFeePerDay,
                );
          final applied =
              data.creditApplied + (data.payment?.creditApplied ?? 0);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              data.listingTitle,
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(child: StatusPill(status: data.status)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      DueBadge(rental: data),
                      const SizedBox(height: 6),
                      InfoRow(label: 'Periodo', value: data.period.label),
                      InfoRow(
                        label: 'Inicio',
                        value: formatDateTime(data.startDate),
                      ),
                      InfoRow(
                        label: 'Devolver antes de',
                        value: formatDateTime(data.dueAt),
                      ),
                      InfoRow(
                        label: 'Monto',
                        value: PriceFormat.money(data.amount),
                      ),
                      InfoRow(
                        label: 'Cargo por retraso',
                        value:
                            '${PriceFormat.money(lateFee)} '
                            '(${PriceFormat.money(data.lateFeePerDay)}/día)',
                      ),
                      if (applied > 0)
                        InfoRow(
                          label: 'Saldo aplicado',
                          value: PriceFormat.money(applied),
                        ),
                      InfoRow(label: 'Rentador', value: data.renterName),
                      InfoRow(label: 'Vendedor', value: data.ownerName),
                      if (data.payment != null)
                        InfoRow(
                          label: 'Referencia de pago',
                          value: data.payment!.reference,
                        ),
                      if (data.rejectionReason != null &&
                          data.rejectionReason!.isNotEmpty)
                        InfoRow(label: 'Motivo', value: data.rejectionReason!),
                    ],
                  ),
                ),
              ),
              if (isOwner && isPending) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _approve(context, ref, data),
                  icon: const Icon(Icons.check),
                  label: const Text('Aprobar solicitud'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: () => _reject(context, ref, data),
                  icon: const Icon(Icons.close),
                  label: const Text('Rechazar solicitud'),
                ),
              ],
              if (isRenter && data.canPay) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PaymentPage(rental: data),
                    ),
                  ),
                  icon: const Icon(Icons.payment),
                  label: const Text('Pagar renta'),
                ),
              ],
              if (isRenter && data.activeTicket != null) ...[
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TicketPage(rentalId: data.id),
                    ),
                  ),
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: const Text('Ver boleto QR'),
                ),
              ],
              const SizedBox(height: 24),
              Text('Historial', style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              RentalTimeline(rental: data),
            ],
          );
        },
      ),
    );
  }

  Future<void> _approve(
    BuildContext context,
    WidgetRef ref,
    Rental rental,
  ) async {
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

  Future<void> _reject(
    BuildContext context,
    WidgetRef ref,
    Rental rental,
  ) async {
    final input = await showTextInputDialog(
      context: context,
      title: 'Rechazar solicitud',
      message: const Text(
        '¿Deseas indicar un motivo opcional para el Rentador?',
      ),
      label: 'Motivo de rechazo (opcional)',
      maxLines: 2,
      confirmLabel: 'Confirmar rechazo',
      destructive: true,
    );
    if (input == null || !context.mounted) return;
    final reason = input.trim();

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
