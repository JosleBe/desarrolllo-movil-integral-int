import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/mock_metric_repository.dart';
import 'metric_snapshot.dart';

abstract interface class MetricRepository {
  Future<MetricSnapshot> snapshot(MetricPeriod period);
}

final metricRepositoryProvider = Provider<MetricRepository>((ref) {
  return MockMetricRepository();
});

final metricPeriodProvider =
    NotifierProvider<MetricPeriodController, MetricPeriod>(
      MetricPeriodController.new,
    );

class MetricPeriodController extends Notifier<MetricPeriod> {
  @override
  MetricPeriod build() => MetricPeriod.month;

  void set(MetricPeriod period) => state = period;
}

final metricsProvider = FutureProvider<MetricSnapshot>((ref) async {
  final period = ref.watch(metricPeriodProvider);
  return ref.watch(metricRepositoryProvider).snapshot(period);
});
