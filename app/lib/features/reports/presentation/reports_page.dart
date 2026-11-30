import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_state_views.dart';
import '../domain/report.dart';
import 'providers/report_providers.dart';

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  ReportType? _filter;

  @override
  Widget build(BuildContext context) {
    final reports = ref.watch(reportsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Reportes')),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Todos'),
                  selected: _filter == null,
                  onSelected: (_) => setState(() => _filter = null),
                ),
                const SizedBox(width: 8),
                ...ReportType.values.map(
                  (type) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(type.label),
                      selected: _filter == type,
                      onSelected: (_) => setState(() => _filter = type),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: reports.when(
              loading: () => const AppLoadingView(),
              error: (e, _) => AppErrorView(
                error: e,
                onRetry: () => ref.invalidate(reportsProvider),
              ),
              data: (items) {
                final filtered = _filter == null
                    ? items
                    : items.where((report) => report.type == _filter).toList();
                if (filtered.isEmpty) {
                  return const AppEmptyView(
                    icon: Icons.filter_alt_off_outlined,
                    message: 'No hay reportes con ese filtro.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _ReportTile(report: filtered[index]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportTile extends ConsumerWidget {
  const _ReportTile({required this.report});

  final Report report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_icon(report.type), size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    report.type.label,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Chip(
                  label: Text(report.status.label),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: report.isPending
                      ? theme.colorScheme.errorContainer
                      : theme.colorScheme.secondaryContainer,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(report.targetLabel, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text(
              'Reportado por ${report.reporterName} · ${_date(report.createdAt)}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(report.reason, style: theme.textTheme.bodyMedium),
            if (report.isPending) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () =>
                          _setStatus(context, ref, ReportStatus.dismissed),
                      child: const Text('Descartar'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () =>
                          _setStatus(context, ref, ReportStatus.resolved),
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Resolver'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref,
    ReportStatus status,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(reportActionsProvider)
          .setStatus(report: report, status: status);
      messenger.showSnackBar(
        SnackBar(content: Text('Reporte ${status.label.toLowerCase()}')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo actualizar el reporte')),
      );
    }
  }

  IconData _icon(ReportType type) {
    return switch (type) {
      ReportType.listing => Icons.inventory_2_outlined,
      ReportType.account => Icons.person_outline,
      ReportType.message => Icons.chat_bubble_outline,
    };
  }

  String _date(DateTime value) {
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$day/$month/${value.year} $hour:$minute';
  }
}
