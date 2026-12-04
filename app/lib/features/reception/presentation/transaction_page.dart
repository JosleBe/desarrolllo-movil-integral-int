import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_state_views.dart';
import '../../admin/presentation/incidence_form_page.dart';
import '../../rentals/domain/qr_ticket.dart';
import '../../rentals/domain/rental.dart';
import '../../rentals/domain/rental_repository.dart';
import '../../rentals/domain/rental_status.dart';
import '../../rentals/presentation/providers/rentals_providers.dart';
import '../../rentals/presentation/widgets/rental_widgets.dart';
import 'providers/reception_providers.dart';
import 'scan_page.dart';

/// Datos de la transacción y acciones de Recepción (HU-18 a HU-21).
///
/// Según el estado de la renta ofrece: recibir del Vendedor (CONFIRMADA),
/// entregar al Rentador (EN RECEPCIÓN, solo con QR escaneado), registrar la
/// devolución (EN RENTA) o retornar al Vendedor (DEVUELTA). Desde aquí
/// también se abre una incidencia (HU-21, HU-22).
class TransactionPage extends ConsumerWidget {
  const TransactionPage({
    required this.rentalId,
    this.scannedToken,
    this.scannedPhase,
    super.key,
  });

  final String rentalId;

  /// Token del QR validado en esta sesión de escaneo (RN-05).
  final String? scannedToken;
  final QrPhase? scannedPhase;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(rentalDetailProvider(rentalId));

    return Scaffold(
      appBar: AppBar(title: const Text('Transacción')),
      body: AsyncContentView<Rental?>(
        value: detail,
        onRetry: () => ref.invalidate(rentalDetailProvider(rentalId)),
        isEmpty: (rental) => rental == null,
        emptyTitle: 'Transacción no encontrada',
        emptyMessage: 'Revisa el código e inténtalo de nuevo.',
        emptyIcon: Icons.qr_code_2_rounded,
        builder: (rental) => _TransactionBody(
          rental: rental!,
          scannedToken: scannedToken,
          scannedPhase: scannedPhase,
        ),
      ),
    );
  }
}

class _TransactionBody extends StatelessWidget {
  const _TransactionBody({
    required this.rental,
    required this.scannedToken,
    required this.scannedPhase,
  });

  final Rental rental;
  final String? scannedToken;
  final QrPhase? scannedPhase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (scannedToken != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _Banner(
              icon: Icons.verified_rounded,
              text:
                  'QR de ${scannedPhase?.label.toLowerCase() ?? 'entrega'} '
                  'válido. Identidad confirmada.',
            ),
          ),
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
                        rental.listingTitle,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    Flexible(child: StatusPill(status: rental.status)),
                  ],
                ),
                const SizedBox(height: 8),
                const Divider(),
                const SizedBox(height: 4),
                InfoRow(label: 'Rentador', value: rental.renterName),
                InfoRow(label: 'Vendedor', value: rental.ownerName),
                InfoRow(label: 'Periodo', value: rental.period.label),
                InfoRow(
                  label: 'Devolver antes de',
                  value: formatDateTime(rental.dueAt),
                ),
                if (rental.itemConditionNote != null)
                  InfoRow(
                    label: 'Estado del artículo',
                    value: rental.itemConditionNote!,
                  ),
                if (rental.receivedBy != null)
                  InfoRow(
                    label: 'Recibido por',
                    value: rental.receivedAt == null
                        ? rental.receivedBy!
                        : '${rental.receivedBy} · '
                              '${formatDateTime(rental.receivedAt!)}',
                  ),
                if (rental.returnedAt != null)
                  InfoRow(
                    label: 'Devuelto el',
                    value: formatDateTime(rental.returnedAt!),
                  ),
                if (rental.hasLateFee)
                  InfoRow(
                    label: 'Cargo por retraso',
                    value: '\$${rental.lateFee.toStringAsFixed(2)}',
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _ActionsForStatus(rental: rental, scannedToken: scannedToken),
        const SizedBox(height: 16),
        Text('Historial', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        RentalTimeline(rental: rental),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => IncidenceFormPage(
                rentalId: rental.id,
                rentalTitle: rental.listingTitle,
              ),
            ),
          ),
          icon: const Icon(Icons.report_problem_outlined),
          label: const Text('Reportar incidencia'),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: scheme.onPrimaryContainer),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Muestra la acción de Recepción correspondiente al estado de la renta.
class _ActionsForStatus extends StatelessWidget {
  const _ActionsForStatus({required this.rental, required this.scannedToken});

  final Rental rental;
  final String? scannedToken;

  @override
  Widget build(BuildContext context) {
    return switch (rental.status) {
      RentalStatus.confirmed => _ReceiveAction(rental: rental),
      RentalStatus.inReception => _DeliverAction(
        rental: rental,
        scannedToken: scannedToken,
      ),
      RentalStatus.onRent => _ReturnAction(rental: rental),
      RentalStatus.returned => _ReturnToSellerAction(rental: rental),
      _ => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No hay acciones de recepción para el estado '
            '"${rental.status.label}".',
          ),
        ),
      ),
    };
  }
}

/// Mixin con el manejo común de "ocupado" y mensajes de las acciones.
mixin _Busy<T extends StatefulWidget> on State<T> {
  bool busy = false;

  Future<void> run(Future<void> Function() action, String success) async {
    setState(() => busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(success)));
    } on RentalException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.title,
    required this.children,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Selector rápido del estado del artículo más una nota libre.
class _ConditionField extends StatelessWidget {
  const _ConditionField({
    required this.controller,
    required this.enabled,
    required this.label,
  });

  static const presets = ['Buen estado', 'Desgaste leve', 'Con daños'];

  final TextEditingController controller;
  final bool enabled;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in presets)
              ActionChip(
                label: Text(preset),
                onPressed: enabled ? () => controller.text = preset : null,
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: controller,
          enabled: enabled,
          decoration: InputDecoration(labelText: label),
        ),
      ],
    );
  }
}

/// HU-19: recibir el artículo del Vendedor con nota del estado.
class _ReceiveAction extends ConsumerStatefulWidget {
  const _ReceiveAction({required this.rental});
  final Rental rental;

  @override
  ConsumerState<_ReceiveAction> createState() => _ReceiveActionState();
}

class _ReceiveActionState extends ConsumerState<_ReceiveAction>
    with _Busy<_ReceiveAction> {
  final _noteController = TextEditingController(text: 'Buen estado');

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _ActionCard(
      title: 'Recibir del Vendedor',
      subtitle: 'Se guardará quién recibe, la fecha y el estado del artículo.',
      children: [
        _ConditionField(
          controller: _noteController,
          enabled: !busy,
          label: 'Estado del artículo',
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: busy
              ? null
              : () => run(
                  () => ref
                      .read(receptionActionsProvider)
                      .receive(
                        rentalId: widget.rental.id,
                        itemCondition: _noteController.text.trim(),
                      ),
                  'Artículo recibido (EN RECEPCIÓN)',
                ),
          icon: const Icon(Icons.inventory_2_outlined),
          label: const Text('Registrar recepción'),
        ),
      ],
    );
  }
}

/// HU-20: entregar al Rentador solo tras un QR escaneado con éxito (RN-05).
class _DeliverAction extends ConsumerStatefulWidget {
  const _DeliverAction({required this.rental, required this.scannedToken});
  final Rental rental;
  final String? scannedToken;

  @override
  ConsumerState<_DeliverAction> createState() => _DeliverActionState();
}

class _DeliverActionState extends ConsumerState<_DeliverAction>
    with _Busy<_DeliverAction> {
  @override
  Widget build(BuildContext context) {
    final token = widget.scannedToken;
    final pickupToken = widget.rental.ticket?.token;
    // Con la API la Recepción no conoce el boleto: el servidor valida el
    // QR escaneado al entregar (RN-05). En el mock se compara localmente.
    final canDeliver =
        token != null && (pickupToken == null || token == pickupToken);

    return _ActionCard(
      title: 'Entregar al Rentador',
      subtitle: canDeliver
          ? 'QR verificado. Confirma la entrega del artículo.'
          : 'Para entregar, escanea el QR de entrega que muestra el Rentador.',
      children: [
        if (canDeliver)
          FilledButton.icon(
            onPressed: busy
                ? null
                : () => run(
                    () => ref
                        .read(receptionActionsProvider)
                        .deliver(
                          rentalId: widget.rental.id,
                          scannedToken: token,
                        ),
                    'Artículo entregado (EN RENTA)',
                  ),
            icon: const Icon(Icons.handshake_outlined),
            label: const Text('Confirmar entrega'),
          )
        else
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => const ScanPage(standalone: true),
              ),
            ),
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: const Text('Escanear QR del Rentador'),
          ),
      ],
    );
  }
}

/// HU-21: registrar la devolución del Rentador (EN RENTA → DEVUELTA).
class _ReturnAction extends ConsumerStatefulWidget {
  const _ReturnAction({required this.rental});
  final Rental rental;

  @override
  ConsumerState<_ReturnAction> createState() => _ReturnActionState();
}

class _ReturnActionState extends ConsumerState<_ReturnAction>
    with _Busy<_ReturnAction> {
  final _noteController = TextEditingController(text: 'Buen estado');

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return _ActionCard(
      title: 'Registrar devolución',
      subtitle:
          'Fecha y hora de registro: ${formatDateTime(now)}. Si el '
          'artículo llega tarde se aplica el cargo por retraso.',
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: DueBadge(rental: widget.rental, now: now),
        ),
        const SizedBox(height: 8),
        _ConditionField(
          controller: _noteController,
          enabled: !busy,
          label: 'Estado del artículo al devolver',
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: busy
              ? null
              : () => run(
                  () => ref
                      .read(receptionActionsProvider)
                      .registerReturn(
                        rentalId: widget.rental.id,
                        itemCondition: _noteController.text.trim(),
                      ),
                  'Devolución registrada (DEVUELTA)',
                ),
          icon: const Icon(Icons.assignment_turned_in_outlined),
          label: const Text('Registrar devolución'),
        ),
      ],
    );
  }
}

/// HU-21: retornar el artículo al Vendedor (DEVUELTA → FINALIZADA).
class _ReturnToSellerAction extends ConsumerStatefulWidget {
  const _ReturnToSellerAction({required this.rental});
  final Rental rental;

  @override
  ConsumerState<_ReturnToSellerAction> createState() =>
      _ReturnToSellerActionState();
}

class _ReturnToSellerActionState extends ConsumerState<_ReturnToSellerAction>
    with _Busy<_ReturnToSellerAction> {
  @override
  Widget build(BuildContext context) {
    return _ActionCard(
      title: 'Retornar al Vendedor',
      subtitle:
          'Entrega el artículo a ${widget.rental.ownerName} para cerrar la '
          'renta.',
      children: [
        FilledButton.icon(
          onPressed: busy
              ? null
              : () => run(
                  () => ref
                      .read(receptionActionsProvider)
                      .returnToSeller(rentalId: widget.rental.id),
                  'Renta finalizada',
                ),
          icon: const Icon(Icons.task_alt_rounded),
          label: const Text('Confirmar retorno'),
        ),
      ],
    );
  }
}
