import '../domain/metric_repository.dart';
import '../domain/metric_snapshot.dart';

class MockMetricRepository implements MetricRepository {
  static const _data = <MetricPeriod, (int, int, int, double, List<double>)>{
    MetricPeriod.week: (
      128,
      46,
      3,
      4820,
      <double>[520, 640, 590, 810, 730, 960, 1070],
    ),
    MetricPeriod.month: (512, 184, 11, 19480, <double>[3100, 4250, 5120, 7010]),
    MetricPeriod.quarter: (1470, 532, 29, 58340, <double>[15200, 18700, 24440]),
    MetricPeriod.year: (
      5380,
      2046,
      94,
      226400,
      <double>[41200, 48700, 55300, 81200],
    ),
  };

  static const _labels = <String>[
    'Lun',
    'Mar',
    'Mié',
    'Jue',
    'Vie',
    'Sáb',
    'Dom',
  ];

  @override
  Future<MetricSnapshot> snapshot(MetricPeriod period) async {
    final row = _data[period] ?? _data[MetricPeriod.month]!;
    final values = row.$5;
    final trend = <MetricTrendPoint>[
      for (var index = 0; index < values.length; index++)
        MetricTrendPoint(
          label: index < _labels.length ? _labels[index] : 'P${index + 1}',
          value: values[index],
        ),
    ];
    return MetricSnapshot(
      users: row.$1,
      rentals: row.$2,
      incidents: row.$3,
      income: row.$4,
      trend: trend,
    );
  }
}
