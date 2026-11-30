import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_theme_scope.dart';
import '../../../core/widgets/async_state_view.dart';
import '../domain/report.dart';
import '../domain/report_repository.dart';

class ReportsQueuePage extends ConsumerStatefulWidget {
  const ReportsQueuePage({super.key});

  @override
  ConsumerState<ReportsQueuePage> createState() => _ReportsQueuePageState();
}

class _ReportsQueuePageState extends ConsumerState<ReportsQueuePage> {
  ReportTargetType? _filter;

  @override
  Widget build(BuildContext context) {
    final reports = ref.watch(reportsQueueProvider);

    return AppThemeScope(
      child: Scaffold(
        appBar: AppBar(title: const Text('Cola de reportes')),
        body: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  for (final option in <ReportTargetType?>[
                    null,
                    ...ReportTargetType.values,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(option?.label ?? 'Todos'),
                        selected: _filter == option,
                        onSelected: (_) => setState(() => _filter = option),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: AsyncStateView<List<Report>>(
                value: reports,
                onRetry: () => ref.invalidate(reportsQueueProvider),
                emptyMessage: 'No hay reportes pendientes en este filtro.',
                builder: (context, items) {
                  final visible = _filter == null
                      ? items
                      : items
                            .where((report) => report.type == _filter)
                            .toList();
                  if (visible.isEmpty) {
                    return const Center(
                      child: Text('No hay reportes para este tipo.'),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) =>
                        _ReportCard(report: visible[index]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportCard extends ConsumerWidget {
  const _ReportCard({required this.report});

  final Report report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Chip(label: Text(report.type.label)),
                const SizedBox(width: 8),
                Chip(label: Text(report.status.label)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Objetivo: ${report.targetId}',
              style: theme.textTheme.bodyMedium,
            ),
            Text(
              'Reportado por: ${report.reporterId}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(report.reason, style: theme.textTheme.bodyMedium),
            Align(
              alignment: Alignment.centerRight,
              child: DropdownButton<ReportStatus>(
                value: report.status,
                items: [
                  for (final status in ReportStatus.values)
                    DropdownMenuItem(value: status, child: Text(status.label)),
                ],
                onChanged: (status) async {
                  if (status == null) return;
                  await ref.read(updateReportStatusProvider)(report.id, status);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
