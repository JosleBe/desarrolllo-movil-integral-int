enum MetricPeriod {
  week('7 días'),
  month('30 días'),
  quarter('Trimestre'),
  year('Año');

  const MetricPeriod(this.label);

  final String label;
}

class MetricTrendPoint {
  const MetricTrendPoint({required this.label, required this.value});

  final String label;
  final double value;

  @override
  bool operator ==(Object other) =>
      other is MetricTrendPoint && other.label == label && other.value == value;

  @override
  int get hashCode => Object.hash(label, value);
}

class MetricSnapshot {
  const MetricSnapshot({
    required this.users,
    required this.rentals,
    required this.incidents,
    required this.income,
    required this.trend,
  });

  final int users;
  final int rentals;
  final int incidents;
  final double income;
  final List<MetricTrendPoint> trend;

  List<double> get trendValues =>
      trend.map((point) => point.value).toList(growable: false);

  MetricSnapshot copyWith({
    int? users,
    int? rentals,
    int? incidents,
    double? income,
    List<MetricTrendPoint>? trend,
  }) {
    return MetricSnapshot(
      users: users ?? this.users,
      rentals: rentals ?? this.rentals,
      incidents: incidents ?? this.incidents,
      income: income ?? this.income,
      trend: trend ?? this.trend,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MetricSnapshot &&
      other.users == users &&
      other.rentals == rentals &&
      other.incidents == incidents &&
      other.income == income &&
      _sameTrend(other.trend);

  @override
  int get hashCode =>
      Object.hash(users, rentals, incidents, income, Object.hashAll(trend));

  bool _sameTrend(List<MetricTrendPoint> other) =>
      trend.length == other.length &&
      trend.every((point) => other.contains(point));
}
