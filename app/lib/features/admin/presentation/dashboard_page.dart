import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_state_views.dart';
import '../domain/dashboard_metrics.dart';
import 'providers/dashboard_providers.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = ref.watch(dashboardMetricsProvider);
    final range = ref.watch(dashboardRangeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard de métricas')),
      body: metrics.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          error: e,
          onRetry: () => ref.invalidate(dashboardMetricsProvider),
        ),
        data: (value) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _RangeSelector(range: range),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 720 ? 4 : 2;
                return GridView.count(
                  crossAxisCount: columns,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.55,
                  children: [
                    _MetricCard(
                      label: 'Usuarios',
                      value: '${value.users}',
                      icon: Icons.people_outline,
                    ),
                    _MetricCard(
                      label: 'Rentas',
                      value: '${value.rentals}',
                      icon: Icons.receipt_long_outlined,
                    ),
                    _MetricCard(
                      label: 'Ingresos',
                      value: _money(value.income),
                      icon: Icons.payments_outlined,
                    ),
                    _MetricCard(
                      label: 'Incidencias',
                      value:
                          '${value.openIncidences} abiertas / '
                          '${value.incidences}',
                      icon: Icons.report_problem_outlined,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            Text(
              'Tendencia de rentas',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _TrendChart(points: value.trend),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('Resumen del periodo'),
                subtitle: Text(
                  'Rentas: ${value.rentals} · Ingresos: '
                  '${_money(value.income)} · Incidencias abiertas: '
                  '${value.openIncidences}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _money(double value) => '\$${value.toStringAsFixed(2)}';
}

class _RangeSelector extends ConsumerWidget {
  const _RangeSelector({required this.range});

  final DateTimeRange? range;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = range == null
        ? 'Todo el tiempo'
        : '${_date(range!.start)} — ${_date(range!.end)}';
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: () => _pickRange(context, ref),
          icon: const Icon(Icons.date_range_outlined),
          label: Text(label),
        ),
        if (range != null)
          TextButton(
            onPressed: () =>
                ref.read(dashboardRangeProvider.notifier).set(null),
            child: const Text('Todo el tiempo'),
          ),
      ],
    );
  }

  Future<void> _pickRange(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: range,
    );
    if (picked != null) {
      ref.read(dashboardRangeProvider.notifier).set(picked);
    }
  }

  String _date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: theme.textTheme.titleLarge),
            ),
            Text(label, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.points});

  final List<DashboardTrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (points.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No hay datos para graficar en este periodo.'),
        ),
      );
    }

    final maxRentals = points.fold<int>(
      1,
      (max, point) => math.max(max, point.rentals),
    );
    final labelStep = math.max(1, (points.length / 6).ceil());

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          height: 200,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: (maxRentals * 1.25).clamp(2, 100).toDouble(),
              barTouchData: BarTouchData(enabled: false),
              titlesData: FlTitlesData(
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= points.length) {
                        return const SizedBox.shrink();
                      }
                      if (index % labelStep != 0) {
                        return const SizedBox.shrink();
                      }
                      final date = points[index].date;
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${date.day}/${date.month}',
                          style: theme.textTheme.labelSmall,
                        ),
                      );
                    },
                  ),
                ),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
              ),
              borderData: FlBorderData(show: false),
              barGroups: List.generate(points.length, (index) {
                return BarChartGroupData(
                  x: index,
                  barRods: [
                    BarChartRodData(
                      toY: points[index].rentals.toDouble(),
                      color: theme.colorScheme.primary,
                      width: points.length > 30 ? 4 : 10,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
