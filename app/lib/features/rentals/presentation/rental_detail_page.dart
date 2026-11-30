import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_state_views.dart';
import '../../catalog/presentation/price_format.dart';
import '../domain/rental.dart';
import 'providers/rentals_providers.dart';
import 'ticket_page.dart';

/// Detalle de una renta abierta desde un aviso (HU-52).
class RentalDetailPage extends ConsumerWidget {
  const RentalDetailPage({required this.rentalId, super.key});

  final String rentalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rental = ref.watch(rentalDetailProvider(rentalId));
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
                        children: [
                          Expanded(
                            child: Text(
                              data.listingTitle,
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          Chip(label: Text(data.status.label)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _InfoRow(label: 'Periodo', value: data.period.label),
                      _InfoRow(
                        label: 'Fecha de inicio',
                        value: _date(data.startDate),
                      ),
                      _InfoRow(
                        label: 'Fecha de fin',
                        value: _date(data.endDate),
                      ),
                      _InfoRow(
                        label: 'Monto',
                        value: PriceFormat.money(data.amount),
                      ),
                      _InfoRow(label: 'Rentador', value: data.renterName),
                      _InfoRow(label: 'Vendedor', value: data.ownerName),
                      if (data.payment != null)
                        _InfoRow(
                          label: 'Referencia de pago',
                          value: data.payment!.reference,
                        ),
                    ],
                  ),
                ),
              ),
              if (data.ticket != null) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TicketPage(rentalId: data.id),
                    ),
                  ),
                  icon: const Icon(Icons.qr_code),
                  label: const Text('Ver boleto QR'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  String _date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
