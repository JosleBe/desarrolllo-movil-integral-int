import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/widgets/async_state_views.dart';
import '../../catalog/presentation/price_format.dart';
import '../domain/qr_ticket.dart';
import '../domain/rental.dart';
import 'providers/rentals_providers.dart';
import 'widgets/rental_widgets.dart';

/// Boleto con el código QR único de una renta (HU-15, HU-17).
///
/// Diseño tipo pase de abordar. Muestra el QR vigente (entrega o, ya
/// recibido el artículo, devolución), los datos de la renta y su estado
/// (vigente / usado / vencido). El Rentador lo consulta cuando quiera.
class TicketPage extends ConsumerWidget {
  const TicketPage({required this.rentalId, super.key});

  final String rentalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(rentalDetailProvider(rentalId));

    return Scaffold(
      appBar: AppBar(title: const Text('Mi boleto')),
      body: AsyncContentView<Rental?>(
        value: detail,
        onRetry: () => ref.invalidate(rentalDetailProvider(rentalId)),
        isEmpty: (rental) => rental?.activeTicket == null,
        emptyTitle: 'Boleto no disponible',
        emptyMessage:
            'Este boleto aún no está disponible. Se genera al confirmarse '
            'el pago.',
        emptyIcon: Icons.qr_code_2_rounded,
        builder: (rental) =>
            _TicketBody(rental: rental!, ticket: rental.activeTicket!),
      ),
    );
  }
}

class _TicketBody extends StatelessWidget {
  const _TicketBody({required this.rental, required this.ticket});

  final Rental rental;
  final QrTicket ticket;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ticket.stateAt(DateTime.now());
    final valid = state == QrState.valid;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Column(
                  children: [
                    // Cabecera del pase.
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF007A5E), Color(0xFF053B2E)],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.backpack_rounded,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'SRUU · Boleto',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Spacer(),
                              _StateChip(state: state),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            rental.listingTitle,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'QR de ${ticket.phase.label.toLowerCase()}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Cuerpo con el QR.
                    Container(
                      width: double.infinity,
                      color: scheme.surfaceContainerLowest,
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          // El QR se atenúa si ya no es válido (HU-17).
                          Opacity(
                            opacity: valid ? 1 : 0.25,
                            child: Semantics(
                              label:
                                  'Código QR del boleto de renta, '
                                  'estado ${state.label}',
                              image: true,
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: QrImageView(
                                  data: ticket.payload,
                                  size: 220,
                                  // ignore: deprecated_member_use
                                  backgroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            valid
                                ? 'Muéstralo en Recepción'
                                : 'Este QR ya no es válido',
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            'Folio ${ticket.token.length > 14 ? ticket.token.substring(0, 14) : ticket.token}…',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Línea de corte.
                    Container(
                      color: scheme.surfaceContainerLowest,
                      child: Row(
                        children: [
                          _Notch(color: scheme.surface, left: true),
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, c) => Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: List.generate(
                                  (c.maxWidth / 10).floor(),
                                  (_) => Container(
                                    width: 5,
                                    height: 2,
                                    color: scheme.outlineVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          _Notch(color: scheme.surface, left: false),
                        ],
                      ),
                    ),
                    Container(
                      width: double.infinity,
                      color: scheme.surfaceContainerLowest,
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                      child: Column(
                        children: [
                          InfoRow(
                            label: 'Monto',
                            value: PriceFormat.money(rental.amount),
                          ),
                          InfoRow(
                            label: 'Devolver antes de',
                            value: formatDateTime(rental.dueAt),
                          ),
                          InfoRow(
                            label: 'QR válido hasta',
                            value: formatDateTime(ticket.expiresAt),
                          ),
                          if (rental.payment != null)
                            InfoRow(
                              label: 'Referencia de pago',
                              value: rental.payment!.reference,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              DueBadge(rental: rental),
            ],
          ),
        ),
      ),
    );
  }
}

class _Notch extends StatelessWidget {
  const _Notch({required this.color, required this.left});

  final Color color;
  final bool left;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        borderRadius: left
            ? const BorderRadius.horizontal(right: Radius.circular(14))
            : const BorderRadius.horizontal(left: Radius.circular(14)),
      ),
    );
  }
}

class _StateChip extends StatelessWidget {
  const _StateChip({required this.state});

  final QrState state;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = switch (state) {
      QrState.valid => (Icons.verified_rounded, 'QR Vigente'),
      QrState.used => (Icons.check_circle_outline, 'QR Usado'),
      QrState.expired => (Icons.timer_off_outlined, 'QR Vencido'),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
