import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/metrics/data/mock_metric_repository.dart';
import 'package:sruu/features/metrics/domain/metric_snapshot.dart';

void main() {
  late MockMetricRepository repository;

  setUp(() => repository = MockMetricRepository());

  test('devuelve métricas y tendencia por periodo', () async {
    final week = await repository.snapshot(MetricPeriod.week);

    expect(week.users, 128);
    expect(week.rentals, 46);
    expect(week.incidents, 3);
    expect(week.income, 4820);
    expect(week.trend, hasLength(7));
    expect(week.trendValues.first, 520);

    final year = await repository.snapshot(MetricPeriod.year);

    expect(year.users, 5380);
    expect(year.income, 226400);
    expect(year.trend, hasLength(4));
    expect(year.trendValues.last, 81200);
  });

  test('copyWith conserva la tendencia original', () async {
    final month = await repository.snapshot(MetricPeriod.month);
    final updated = month.copyWith(users: 600);

    expect(updated.users, 600);
    expect(updated.rentals, month.rentals);
    expect(updated.trend, equals(month.trend));
    expect(updated, isNot(month));
  });
}
