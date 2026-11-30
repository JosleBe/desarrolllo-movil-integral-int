import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_state_views.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../../catalog/presentation/price_format.dart';
import '../domain/late_fee.dart';
import '../domain/rental.dart';
import '../domain/rental_status.dart';
import 'providers/rental_actions.dart';
import 'providers/rentals_providers.dart';
import 'ticket_page.dart';

/// Detalle de una renta abierta desde un aviso (HU-39, HU-40, HU-52).
class RentalDetailPage extends ConsumerStatefulWidget {
  const RentalDetailPage({required this.rentalId, super.key});

  final String rentalId;

  @override
  ConsumerState<RentalDetailPage> createState() => _RentalDetailPageState();
}

class _RentalDetailPageState extends ConsumerState<RentalDetailPage> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo completar la operación: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rental = ref.watch(rentalDetailProvider(widget.rentalId));
    final userId = ref.watch(authControllerProvider).user?.id;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de renta')),
      body: AsyncContentView<Rental?>(
        value: rental,
        onRetry: () => ref.invalidate(rentalDetailProvider(widget.rentalId)),
        isEmpty: (value) => value == null,
        emptyTitle: 'Renta no encontrada',
        emptyMessage: 'Esta renta ya no está disponible.',
        emptyIcon: Icons.receipt_long_outlined,
        builder: (value) {
          final data = value!;
          final balanceValue = ref.watch(
            creditBalanceProvider(userId ?? data.renterId),
          );
          final lateFee = data.returnedAt != null
              ? data.lateFee
              : LateFeeCalculator.calculate(
                  dueAt: data.dueAt,
                  returnedAt: DateTime.now(),
                  dailyFee: 25,
                );
          final applied =
              data.creditApplied + (data.payment?.creditApplied ?? 0);
          final balance = balanceValue.value?.balance ?? 0;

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
                      _InfoRow(label: 'Vence', value: _date(data.dueAt)),
                      _InfoRow(
                        label: 'Monto',
                        value: PriceFormat.money(data.amount),
                      ),
                      _InfoRow(
                        label: 'Cargo por retraso',
                        value: PriceFormat.money(lateFee),
                      ),
                      _InfoRow(
                        label: 'Crédito aplicado',
                        value: PriceFormat.money(applied),
                      ),
                      _InfoRow(
                        label: 'Saldo disponible',
                        value: PriceFormat.money(balance),
                      ),
                      _InfoRow(
                        label: 'QR invalidado',
                        value: data.isQrInvalidated ? 'Sí' : 'No',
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
              if (data.canPay) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          await ref.read(rentalActionsProvider).pay(data.id);
                        }),
                  child: const Text('Pagar renta'),
                ),
                if (balance > 0) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                            final useCredit = balance < data.amount
                                ? balance
                                : data.amount;
                            await ref
                                .read(rentalActionsProvider)
                                .payWithCredit(data.id, useCredit);
                          }),
                    child: Text(
                      'Pagar con saldo (${PriceFormat.money(balance)})',
                    ),
                  ),
                ],
              ],
              if (data.status == RentalStatus.onRent) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          await ref
                              .read(rentalActionsProvider)
                              .registerReturn(data.id);
                        }),
                  icon: const Icon(Icons.assignment_return),
                  label: const Text('Registrar devolución'),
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
