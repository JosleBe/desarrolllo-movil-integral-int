import 'package:flutter/material.dart';
import '../../../core/config/env.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/providers/auth_controller.dart';
import '../../catalog/presentation/price_format.dart';
import '../domain/credit_balance.dart';
import '../domain/rental.dart';
import '../domain/rental_repository.dart';
import 'providers/rental_actions.dart';
import 'providers/rentals_providers.dart';
import 'ticket_page.dart';
import 'widgets/rental_widgets.dart';

/// Pago de una renta (HU-14, HU-40).
///
/// Con la API, el cobro con tarjeta lo hace Stripe (hoja de pago) y el
/// backend lo confirma por webhook. Solo en desarrollo hay un interruptor para
/// forzar un pago fallido y probar el reintento. Si el Rentador tiene saldo a
/// favor puede aplicarlo como descuento (HU-40). Con éxito, la renta pasa a
/// PAGADA y CONFIRMADA y se abre el boleto con QR.
class PaymentPage extends ConsumerStatefulWidget {
  const PaymentPage({required this.rental, super.key});

  final Rental rental;

  @override
  ConsumerState<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends ConsumerState<PaymentPage> {
  bool _paying = false;
  bool _simulateSuccess = true;
  bool _useCredit = false;
  String? _lastError;

  Future<void> _pay(double credit) async {
    setState(() {
      _paying = true;
      _lastError = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final confirmed = await ref
          .read(rentalActionsProvider)
          .pay(
            widget.rental.id,
            forceSuccess: !Env.isDev || _simulateSuccess,
            useCredit: credit,
          );
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Pago confirmado. Boleto generado.')),
      );
      navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => TicketPage(rentalId: confirmed.id),
        ),
      );
    } on PaymentCancelled catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } on PaymentProcessing catch (e) {
      ref.invalidate(rentalDetailProvider(widget.rental.id));
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      navigator.pop();
    } on RentalException catch (e) {
      setState(() => _lastError = e.message);
    } on InsufficientCredit catch (e) {
      setState(() => _lastError = e.message);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rental = widget.rental;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final userId = ref.watch(authControllerProvider).user?.id ?? '';
    final balance =
        ref.watch(creditBalanceProvider(userId)).value?.balance ?? 0;
    final credit = _useCredit
        ? (balance < rental.amount ? balance : rental.amount)
        : 0.0;
    final total = rental.amount - credit;

    return Scaffold(
      appBar: AppBar(title: const Text('Pagar renta')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Resumen', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 8),
                          InfoRow(
                            label: 'Artículo',
                            value: rental.listingTitle,
                          ),
                          InfoRow(label: 'Periodo', value: rental.period.label),
                          InfoRow(
                            label: 'Desde',
                            value: formatDateTime(rental.startDate),
                          ),
                          InfoRow(
                            label: 'Hasta',
                            value: formatDateTime(rental.endDate),
                          ),
                          InfoRow(
                            label: 'Subtotal',
                            value: PriceFormat.money(rental.amount),
                          ),
                          if (credit > 0)
                            InfoRow(
                              label: 'Saldo a favor',
                              value: '- ${PriceFormat.money(credit)}',
                            ),
                          const Divider(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Total',
                                  style: theme.textTheme.titleLarge,
                                ),
                              ),
                              Text(
                                PriceFormat.money(total),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (balance > 0)
                    Card(
                      child: SwitchListTile(
                        secondary: const Icon(
                          Icons.account_balance_wallet_outlined,
                        ),
                        title: const Text('Usar mi saldo a favor'),
                        subtitle: Text(
                          'Disponible: ${PriceFormat.money(balance)}',
                        ),
                        value: _useCredit,
                        onChanged: _paying
                            ? null
                            : (v) => setState(() => _useCredit = v),
                      ),
                    ),
                  if (Env.isDev) ...[
                    const SizedBox(height: 12),
                    Card(
                      child: SwitchListTile(
                        secondary: const Icon(Icons.science_outlined),
                        title: const Text('Simular pago exitoso'),
                        subtitle: const Text(
                          'Desactívalo para probar un pago fallido y el '
                          'reintento.',
                        ),
                        value: _simulateSuccess,
                        onChanged: _paying
                            ? null
                            : (v) => setState(() => _simulateSuccess = v),
                      ),
                    ),
                  ],
                  if (_lastError != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.errorContainer,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                color: scheme.onErrorContainer,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '$_lastError Tu renta sigue sin '
                                  'confirmar; puedes reintentar.',
                                  style: TextStyle(
                                    color: scheme.onErrorContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _paying ? null : () => _pay(credit),
                    icon: _paying
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            _lastError == null
                                ? Icons.lock_outline_rounded
                                : Icons.refresh,
                          ),
                    label: Text(
                      _paying
                          ? 'Procesando...'
                          : (_lastError == null
                                ? 'Pagar ${PriceFormat.money(total)}'
                                : 'Reintentar pago'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pago procesado de forma segura. Recibirás tu boleto QR '
                    'al confirmarse.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
