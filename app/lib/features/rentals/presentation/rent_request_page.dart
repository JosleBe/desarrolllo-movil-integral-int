import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../catalog/domain/catalog_enums.dart';
import '../../catalog/domain/listing.dart';
import '../../catalog/presentation/price_format.dart';
import '../domain/rental_repository.dart';
import 'providers/rental_actions.dart';
import 'widgets/rental_widgets.dart';

/// Solicitud de renta (HU-13): periodo, fechas y horarios, con el precio
/// visible antes de solicitar (HU-08). La renta queda pendiente de
/// aprobación del Vendedor (HU-38); el pago se habilita al aprobarse.
class RentRequestPage extends ConsumerStatefulWidget {
  const RentRequestPage({required this.listing, super.key});

  final Listing listing;

  @override
  ConsumerState<RentRequestPage> createState() => _RentRequestPageState();
}

class _RentRequestPageState extends ConsumerState<RentRequestPage> {
  late RentalPeriod _period;
  late DateTime _start;
  late DateTime _end;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _period = widget.listing.prices.first.period;
    final now = DateTime.now();
    // Próxima hora en punto como inicio sugerido.
    _start = DateTime(now.year, now.month, now.day, now.hour + 1);
    _end = _start.add(_defaultSpan(_period));
  }

  Duration _defaultSpan(RentalPeriod period) => switch (period) {
    RentalPeriod.hour => const Duration(hours: 2),
    RentalPeriod.day => const Duration(days: 1),
    RentalPeriod.week => const Duration(days: 7),
  };

  double get _unitPrice =>
      widget.listing.prices.firstWhere((p) => p.period == _period).amount;

  int get _units => rentalUnits(_period, _start, _end);

  double get _estimated => _unitPrice * _units;

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
      initialDate: initial.isBefore(now) ? now : initial,
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickStart() async {
    final picked = await _pickDateTime(_start);
    if (picked == null) return;
    setState(() {
      _start = picked;
      if (!_end.isAfter(_start)) _end = _start.add(_defaultSpan(_period));
    });
  }

  Future<void> _pickEnd() async {
    final picked = await _pickDateTime(_end);
    if (picked == null) return;
    setState(() => _end = picked);
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!_end.isAfter(_start)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('La devolución debe ser posterior al inicio'),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    final navigator = Navigator.of(context);
    final listing = widget.listing;
    try {
      await ref
          .read(rentalActionsProvider)
          .request(
            RentalRequest(
              listingId: listing.id,
              listingTitle: listing.title,
              ownerId: listing.ownerId,
              ownerName: listing.ownerName,
              lateFeePerDay: listing.lateFeePerDay,
              unitPrice: _unitPrice,
              period: _period,
              startDate: _start,
              endDate: _end,
            ),
            listing: listing,
          );
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Solicitud enviada. Podrás pagar cuando el vendedor la apruebe.',
          ),
        ),
      );
      navigator.pop();
    } on RentalException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Solicitar renta')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(listing.title, style: theme.textTheme.headlineSmall),
                  Text(
                    'de ${listing.ownerName}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text('Periodo', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  // Solo los periodos que la publicación ofrece (HU-08).
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in listing.prices)
                        ChoiceChip(
                          label: Text(
                            '${option.period.label} · '
                            '${PriceFormat.money(option.amount)}',
                          ),
                          selected: _period == option.period,
                          showCheckmark: false,
                          onSelected: (_) => setState(() {
                            _period = option.period;
                            _end = _start.add(_defaultSpan(_period));
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text('Fechas y horarios', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.play_circle_outline),
                          title: const Text('Recoger'),
                          subtitle: Text(formatDateTime(_start)),
                          trailing: const Icon(Icons.edit_calendar_outlined),
                          onTap: _submitting ? null : _pickStart,
                        ),
                        const Divider(indent: 16, endIndent: 16),
                        ListTile(
                          leading: const Icon(Icons.stop_circle_outlined),
                          title: const Text('Devolver'),
                          subtitle: Text(formatDateTime(_end)),
                          trailing: const Icon(Icons.edit_calendar_outlined),
                          onTap: _submitting ? null : _pickEnd,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total estimado',
                                  style: TextStyle(
                                    color: scheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '$_units × ${PriceFormat.money(_unitPrice)} '
                                  '(${PriceFormat.periodUnit(_period)})',
                                  style: TextStyle(
                                    color: scheme.onPrimaryContainer,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            PriceFormat.money(_estimated),
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Cargo por retraso: '
                    '${PriceFormat.money(listing.lateFeePerDay)} por día. '
                    'El vendedor debe aprobar tu solicitud antes del pago.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: _submitting
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Solicitar'),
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
