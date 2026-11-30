import '../../auth/domain/user.dart';
import '../../rentals/domain/rental.dart';
import 'incidence.dart';

class MetricsRange {
  const MetricsRange({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  bool contains(DateTime value) {
    return !value.isBefore(start) && !value.isAfter(end);
  }
}

class DashboardTrendPoint {
  const DashboardTrendPoint({
    required this.date,
    required this.rentals,
    required this.income,
  });

  final DateTime date;
  final int rentals;
  final double income;
}

class DashboardMetrics {
  const DashboardMetrics({
    required this.users,
    required this.rentals,
    required this.income,
    required this.incidences,
    required this.openIncidences,
    required this.trend,
  });

  final int users;
  final int rentals;
  final double income;
  final int incidences;
  final int openIncidences;
  final List<DashboardTrendPoint> trend;

  static DashboardMetrics calculate({
    required Iterable<User> users,
    required Iterable<Rental> rentals,
    required Iterable<Incidence> incidences,
    MetricsRange? range,
    DateTime? now,
  }) {
    final anchor = now ?? DateTime.now();
    final end = _day(range?.end ?? anchor);
    final start = _day(
      range?.start ?? anchor.subtract(const Duration(days: 29)),
    );

    final filteredRentals = rentals
        .where((rental) => _inRange(rental.startDate, start, end))
        .toList(growable: false);
    final filteredIncidences = incidences
        .where((incidence) => _inRange(incidence.createdAt, start, end))
        .toList(growable: false);

    final income = filteredRentals.fold<double>(
      0,
      (sum, rental) => sum + (rental.payment?.amount ?? 0),
    );

    final dayCount = end.difference(start).inDays + 1;
    final trend = List<DashboardTrendPoint>.generate(dayCount, (index) {
      final date = start.add(Duration(days: index));
      final dayRentals = filteredRentals
          .where((rental) => _sameDay(rental.startDate, date))
          .toList(growable: false);
      final dayIncome = filteredRentals.fold<double>(0, (sum, rental) {
        final paidAt = rental.payment?.paidAt;
        if (paidAt == null || !_sameDay(paidAt, date)) return sum;
        return sum + rental.payment!.amount;
      });
      return DashboardTrendPoint(
        date: date,
        rentals: dayRentals.length,
        income: dayIncome,
      );
    });

    return DashboardMetrics(
      users: users.length,
      rentals: filteredRentals.length,
      income: income,
      incidences: filteredIncidences.length,
      openIncidences: filteredIncidences.where((i) => i.isOpen).length,
      trend: trend,
    );
  }

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static bool _inRange(DateTime value, DateTime start, DateTime end) {
    final day = _day(value);
    return !day.isBefore(start) && !day.isAfter(end);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
