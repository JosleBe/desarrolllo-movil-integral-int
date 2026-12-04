import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_state_views.dart';
import '../../rentals/domain/rental.dart';
import '../../rentals/domain/rental_status.dart';
import '../../rentals/presentation/widgets/rental_widgets.dart';
import 'providers/reception_providers.dart';
import 'scan_page.dart';
import 'transaction_page.dart';

/// Inicio del personal de Recepción (Épica 4).
///
/// Acceso directo al escáner (HU-18) y la cola de trabajo por estado:
/// artículos por recibir del Vendedor (HU-19), por entregar (HU-20), en
/// renta (HU-21) y por retornar al Vendedor (HU-21).
class ReceptionHomePage extends ConsumerWidget {
  const ReceptionHomePage({super.key});

  static const _sections = [
    (
      status: RentalStatus.confirmed,
      title: 'Por recibir del Vendedor',
      empty: 'No hay artículos por recibir.',
    ),
    (
      status: RentalStatus.inReception,
      title: 'Listos para entregar',
      empty: 'No hay artículos en resguardo.',
    ),
    (
      status: RentalStatus.onRent,
      title: 'En renta (devolución pendiente)',
      empty: 'No hay rentas en curso.',
    ),
    (
      status: RentalStatus.returned,
      title: 'Por retornar al Vendedor',
      empty: 'No hay artículos devueltos pendientes.',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(receptionQueueProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(receptionQueueProvider);
        await ref.read(receptionQueueProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const _ScanHero(),
          const SizedBox(height: 20),
          ...queue.when(
            loading: () => [
              const SizedBox(height: 300, child: AppLoadingView()),
            ],
            error: (e, _) => [
              AppErrorView(
                error: e,
                onRetry: () => ref.invalidate(receptionQueueProvider),
              ),
            ],
            data: (rentals) => [
              for (final section in _sections)
                _QueueSection(
                  title: section.title,
                  emptyMessage: section.empty,
                  rentals: rentals
                      .where((r) => r.status == section.status)
                      .toList(),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScanHero extends StatelessWidget {
  const _ScanHero();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.secondary,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const ScanPage(standalone: true),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  Icons.qr_code_scanner_rounded,
                  color: scheme.onPrimary,
                  size: 30,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Escanear QR',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: scheme.onSecondary,
                      ),
                    ),
                    Text(
                      'Valida el boleto para entregar o recibir devoluciones',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: scheme.onSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _QueueSection extends StatelessWidget {
  const _QueueSection({
    required this.title,
    required this.emptyMessage,
    required this.rentals,
  });

  final String title;
  final String emptyMessage;
  final List<Rental> rentals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              Text(
                '${rentals.length}',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (rentals.isEmpty)
            Text(
              emptyMessage,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            for (final rental in rentals)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    title: Text(rental.listingTitle),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('${rental.renterName} · ${rental.ownerName}'),
                          DueBadge(rental: rental),
                        ],
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TransactionPage(rentalId: rental.id),
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
