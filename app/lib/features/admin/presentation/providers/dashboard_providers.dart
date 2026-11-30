import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../rentals/presentation/providers/rentals_providers.dart';
import '../../domain/dashboard_metrics.dart';
import 'admin_providers.dart';

final dashboardRangeProvider =
    NotifierProvider<DashboardRangeController, DateTimeRange?>(
      DashboardRangeController.new,
    );

class DashboardRangeController extends Notifier<DateTimeRange?> {
  @override
  DateTimeRange? build() {
    final now = DateTime.now();
    return DateTimeRange(
      start: DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 29)),
      end: DateTime(now.year, now.month, now.day),
    );
  }

  void set(DateTimeRange? range) => state = range;
}

final dashboardMetricsProvider = FutureProvider<DashboardMetrics>((ref) async {
  final users = await ref.watch(adminUsersProvider.future);
  final rentals = await ref.watch(rentalRepositoryProvider).listAll();
  final incidences = await ref.watch(incidenceRepositoryProvider).listAll();
  final range = ref.watch(dashboardRangeProvider);

  return DashboardMetrics.calculate(
    users: users,
    rentals: rentals,
    incidences: incidences,
    range: range == null
        ? null
        : MetricsRange(start: range.start, end: range.end),
  );
});
