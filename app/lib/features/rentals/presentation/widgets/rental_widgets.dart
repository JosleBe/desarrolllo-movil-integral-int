import 'package:flutter/material.dart';

import '../../domain/rental.dart';
import '../../domain/rental_status.dart';

/// Formato corto de fecha y hora: `05/03 14:30`.
String formatDateTime(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

/// Colores e icono por estado de la renta. Mantiene el mismo código visual
/// en todas las pantallas (rentador, vendedor, recepción y admin).
({Color background, Color foreground, IconData icon}) statusStyle(
  BuildContext context,
  RentalStatus status,
) {
  final scheme = Theme.of(context).colorScheme;
  final dark = Theme.of(context).brightness == Brightness.dark;
  Color tone(int light, int night) => Color(dark ? night : light);

  return switch (status) {
    RentalStatus.pendingApproval || RentalStatus.requested => (
      background: tone(0xFFFFF1D6, 0xFF3D2E0B),
      foreground: tone(0xFF7A4B00, 0xFFFFD58A),
      icon: Icons.hourglass_top_rounded,
    ),
    RentalStatus.approved => (
      background: tone(0xFFE3EEFF, 0xFF13284A),
      foreground: tone(0xFF1C4FA0, 0xFFB5CEFF),
      icon: Icons.thumb_up_alt_outlined,
    ),
    RentalStatus.paid || RentalStatus.confirmed => (
      background: scheme.primaryContainer,
      foreground: scheme.onPrimaryContainer,
      icon: Icons.qr_code_2_rounded,
    ),
    RentalStatus.inReception || RentalStatus.delivered => (
      background: tone(0xFFEDE4FF, 0xFF2C1D4D),
      foreground: tone(0xFF5B2DB3, 0xFFD6C4FF),
      icon: Icons.storefront_outlined,
    ),
    RentalStatus.onRent => (
      background: scheme.primaryContainer,
      foreground: scheme.onPrimaryContainer,
      icon: Icons.backpack_outlined,
    ),
    RentalStatus.returned || RentalStatus.finished => (
      background: scheme.surfaceContainerHighest,
      foreground: scheme.onSurface,
      icon: Icons.task_alt_rounded,
    ),
    RentalStatus.cancelled || RentalStatus.rejected => (
      background: scheme.errorContainer,
      foreground: scheme.onErrorContainer,
      icon: Icons.block_rounded,
    ),
    RentalStatus.incident => (
      background: scheme.tertiaryContainer,
      foreground: scheme.onTertiaryContainer,
      icon: Icons.report_problem_outlined,
    ),
  };
}

/// Píldora de estado con icono y texto (no depende solo del color).
class StatusPill extends StatelessWidget {
  const StatusPill({required this.status, super.key});

  final RentalStatus status;

  @override
  Widget build(BuildContext context) {
    final style = statusStyle(context, status);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(style.icon, size: 14, color: style.foreground),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                status.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: style.foreground,
                  fontSize: 12,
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

/// Indicador de vencimiento de la devolución (HU-39): faltan menos de 24 h
/// o ya venció.
class DueBadge extends StatelessWidget {
  const DueBadge({required this.rental, this.now, super.key});

  final Rental rental;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final reference = now ?? DateTime.now();
    final scheme = Theme.of(context).colorScheme;
    final overdue = rental.isOverdue(reference);
    final soon = rental.dueSoon(reference);
    if (!overdue && !soon) return const SizedBox.shrink();

    final left = rental.timeLeft(reference);
    final text = overdue
        ? 'Venció hace ${_human(-left)}'
        : 'Devuelve en ${_human(left)}';
    final bg = overdue ? scheme.errorContainer : scheme.tertiaryContainer;
    final fg = overdue ? scheme.onErrorContainer : scheme.onTertiaryContainer;

    return Semantics(
      label: overdue ? 'Renta vencida. $text' : 'Vence pronto. $text',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                overdue ? Icons.alarm_off_rounded : Icons.alarm_rounded,
                size: 16,
                color: fg,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  text,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _human(Duration d) {
    if (d.inDays >= 1) return '${d.inDays} d ${d.inHours % 24} h';
    if (d.inHours >= 1) return '${d.inHours} h ${d.inMinutes % 60} min';
    return '${d.inMinutes.clamp(1, 59)} min';
  }
}

/// Línea de tiempo del historial de una renta (HU-23).
class RentalTimeline extends StatelessWidget {
  const RentalTimeline({required this.rental, super.key});

  final Rental rental;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final events = rental.history;
    if (events.isEmpty) {
      return Text(
        'Sin movimientos registrados.',
        style: theme.textTheme.bodySmall,
      );
    }
    return Column(
      children: [
        for (var i = 0; i < events.length; i++)
          _TimelineRow(event: events[i], isLast: i == events.length - 1),
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.event, required this.isLast});

  final RentalEvent event;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = statusStyle(context, event.status);
    final details = [
      formatDateTime(event.at),
      if (event.actor != null) event.actor!,
    ].join(' · ');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 32,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: style.background,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(style.icon, size: 15, color: style.foreground),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14, top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(event.status.label, style: theme.textTheme.titleSmall),
                  Text(
                    details,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (event.note != null && event.note!.isNotEmpty)
                    Text(event.note!, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila etiqueta / valor para fichas de detalle.
class InfoRow extends StatelessWidget {
  const InfoRow({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
