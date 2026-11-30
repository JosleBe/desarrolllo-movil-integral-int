import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/providers/auth_controller.dart';
import '../domain/late_fee.dart';
import '../domain/rental_status.dart';
import 'providers/rental_actions.dart';
import 'providers/rentals_providers.dart';

class RentalDetailPage extends ConsumerStatefulWidget {
  const RentalDetailPage({required this.rentalId, super.key});

  final String rentalId;

  @override
  ConsumerState<RentalDetailPage> createState() => _RentalDetailPageState();
}

class _RentalDetailPageState extends ConsumerState<RentalDetailPage> {
  bool _busy = false;

  String _formatDate(DateTime date) => date.toLocal().toString().split('.').first;

  String _money(double value) => '\$${value.toStringAsFixed(2)}';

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
    final theme = Theme.of(context);
    final detail = ref.watch(rentalDetailProvider(widget.rentalId));
    final userId = ref.watch(authControllerProvider).user?.id;

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de renta')),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Error: $error')),
        data: (rental) {
          if (rental == null) {
            return const Center(child: Text('No se encontró la renta.'));
          }
          final balanceValue = ref.watch(
            creditBalanceProvider(userId ?? rental.renterId),
          );
          final lateFee = rental.returnedAt != null
              ? rental.lateFee
              : LateFeeCalculator.calculate(
                  dueAt: rental.dueAt,
                  returnedAt: DateTime.now(),
                  dailyFee: 25,
                );
          final applied = rental.creditApplied +
              (rental.payment?.creditApplied ?? 0);
          final balance = balanceValue.value?.balance ?? 0;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  rental.listingTitle,
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Estado: ${rental.status.label}'),
                        const SizedBox(height: 8),
                        Text('Vence: ${_formatDate(rental.dueAt)}'),
                        const SizedBox(height: 8),
                        Text('Cargo por retraso: ${_money(lateFee)}'),
                        const SizedBox(height: 8),
                        Text('Crédito aplicado: ${_money(applied)}'),
                        const SizedBox(height: 8),
                        Text(
                          'QR invalidado: ${rental.isQrInvalidated ? 'Sí' : 'No'}',
                        ),
                        const SizedBox(height: 8),
                        Text('Saldo disponible: ${_money(balance)}'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (rental.canPay) ...[
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                            await ref
                                .read(rentalActionsProvider)
                                .pay(rental.id);
                          }),
                    child: const Text('Pagar renta'),
                  ),
                  if (balance > 0) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(() async {
                              final useCredit = balance < rental.amount
                                  ? balance
                                  : rental.amount;
                              await ref
                                  .read(rentalActionsProvider)
                                  .payWithCredit(rental.id, useCredit);
                            }),
                      child: Text('Pagar con saldo (${_money(balance)})'),
                    ),
                  ],
                ],
                if (rental.status == RentalStatus.onRent) ...[
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                            await ref
                                .read(rentalActionsProvider)
                                .registerReturn(rental.id);
                          }),
                    icon: const Icon(Icons.assignment_return),
                    label: const Text('Registrar devolución'),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
