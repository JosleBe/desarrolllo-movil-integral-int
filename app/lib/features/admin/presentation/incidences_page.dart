import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_state_views.dart';
import '../../rentals/presentation/providers/rentals_providers.dart';
import '../../rentals/presentation/widgets/rental_widgets.dart';
import '../domain/incidence.dart';
import 'providers/admin_providers.dart';

/// Panel del Administrador para revisar y resolver incidencias (HU-23).
class IncidencesPage extends ConsumerWidget {
  const IncidencesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final incidences = ref.watch(incidencesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Incidencias')),
      body: AsyncContentView<List<Incidence>>(
        value: incidences,
        onRetry: () => ref.invalidate(incidencesProvider),
        isEmpty: (items) => items.isEmpty,
        emptyIcon: Icons.verified_user_outlined,
        emptyTitle: 'Todo en orden',
        emptyMessage: 'No hay incidencias reportadas.',
        builder: (items) => ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) =>
              _IncidenceTile(incidence: items[index]),
        ),
      ),
    );
  }
}

class _IncidenceStatusPill extends StatelessWidget {
  const _IncidenceStatusPill({required this.status});

  final IncidenceStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      IncidenceStatus.open => (scheme.errorContainer, scheme.onErrorContainer),
      IncidenceStatus.inReview => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      IncidenceStatus.resolved => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          status.label,
          style: TextStyle(
            color: fg,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _IncidenceTile extends StatelessWidget {
  const _IncidenceTile({required this.incidence});

  final Incidence incidence;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.tertiaryContainer,
          foregroundColor: theme.colorScheme.onTertiaryContainer,
          child: const Icon(Icons.report_problem_outlined),
        ),
        title: Text(incidence.rentalTitle),
        subtitle: Text(
          '${incidence.type.label} · por ${incidence.reportedBy}\n'
          '${formatDateTime(incidence.createdAt)}',
        ),
        isThreeLine: true,
        trailing: _IncidenceStatusPill(status: incidence.status),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => IncidenceDetailPage(incidenceId: incidence.id),
          ),
        ),
      ),
    );
  }
}

/// Detalle de una incidencia: evidencia (descripción del reporte), datos e
/// historial de la renta involucrada y acciones para cambiar su estado o
/// resolverla (HU-23). Cada cambio queda en la bitácora.
class IncidenceDetailPage extends ConsumerWidget {
  const IncidenceDetailPage({required this.incidenceId, super.key});

  final String incidenceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final incidences = ref.watch(incidencesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Incidencia')),
      body: AsyncContentView<List<Incidence>>(
        value: incidences,
        onRetry: () => ref.invalidate(incidencesProvider),
        isEmpty: (items) => !items.any((i) => i.id == incidenceId),
        emptyMessage: 'La incidencia ya no existe.',
        builder: (items) {
          final incidence = items.firstWhere((i) => i.id == incidenceId);
          return _IncidenceDetail(incidence: incidence);
        },
      ),
    );
  }
}

class _IncidenceDetail extends ConsumerWidget {
  const _IncidenceDetail({required this.incidence});

  final Incidence incidence;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final rental = ref.watch(rentalDetailProvider(incidence.rentalId));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                incidence.type.label,
                style: theme.textTheme.headlineSmall,
              ),
            ),
            _IncidenceStatusPill(status: incidence.status),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Reportada por ${incidence.reportedBy} · '
          '${formatDateTime(incidence.createdAt)}',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        Text('Evidencia', style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(incidence.description),
          ),
        ),
        if (incidence.resolution != null) ...[
          const SizedBox(height: 12),
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Resolución: ${incidence.resolution}',
                style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text('Renta involucrada', style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        rental.when(
          loading: () => const AppLoadingView(),
          error: (e, _) => AppErrorView(error: e),
          data: (r) {
            if (r == null) return const Text('La renta ya no existe.');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                r.listingTitle,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            Flexible(child: StatusPill(status: r.status)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        InfoRow(label: 'Rentador', value: r.renterName),
                        InfoRow(label: 'Vendedor', value: r.ownerName),
                        InfoRow(
                          label: 'Periodo',
                          value:
                              '${formatDateTime(r.startDate)} → '
                              '${formatDateTime(r.endDate)}',
                        ),
                        if (r.itemConditionNote != null)
                          InfoRow(
                            label: 'Estado registrado',
                            value: r.itemConditionNote!,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Historial de la renta',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                RentalTimeline(rental: r),
              ],
            );
          },
        ),
        if (incidence.isOpen) ...[
          const SizedBox(height: 16),
          if (incidence.status == IncidenceStatus.open)
            OutlinedButton.icon(
              onPressed: () => ref
                  .read(adminActionsProvider)
                  .updateIncidenceStatus(
                    incidenceId: incidence.id,
                    status: IncidenceStatus.inReview,
                  ),
              icon: const Icon(Icons.manage_search_rounded),
              label: const Text('Marcar en revisión'),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => _resolve(context, ref),
            icon: const Icon(Icons.check),
            label: const Text('Registrar resolución'),
          ),
        ],
      ],
    );
  }

  Future<void> _resolve(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final resolution = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resolver incidencia'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Resolución',
            hintText: 'Describe cómo se resolvió el caso',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (resolution == null || resolution.trim().isEmpty) return;
    if (!context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    await ref
        .read(adminActionsProvider)
        .resolveIncidence(incidenceId: incidence.id, resolution: resolution);
    messenger.showSnackBar(
      const SnackBar(content: Text('Incidencia resuelta y registrada')),
    );
  }
}
