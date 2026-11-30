import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/domain/dashboard_metrics.dart';
import 'package:sruu/features/admin/domain/incidence.dart';
import 'package:sruu/features/auth/domain/user.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/rentals/domain/payment.dart';
import 'package:sruu/features/rentals/domain/rental.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';

void main() {
  final now = DateTime(2026, 1, 31, 12);

  final users = List<User>.generate(
    3,
    (index) => User(
      id: 'u-$index',
      email: 'u$index@utez.edu.mx',
      fullName: 'Usuario $index',
    ),
  );

  Rental rental({
    required String id,
    required DateTime start,
    double amount = 0,
    DateTime? paidAt,
  }) {
    return Rental(
      id: id,
      listingId: 'l-$id',
      listingTitle: 'Artículo $id',
      renterId: 'u-1',
      renterName: 'Rentador',
      ownerId: 'u-2',
      ownerName: 'Vendedor',
      period: RentalPeriod.day,
      startDate: start,
      endDate: start.add(const Duration(days: 2)),
      amount: amount,
      status: RentalStatus.finished,
      payment: paidAt == null
          ? null
          : Payment(reference: 'ref-$id', amount: amount, paidAt: paidAt),
    );
  }

  Incidence incidence({
    required String id,
    required DateTime createdAt,
    IncidenceStatus status = IncidenceStatus.open,
  }) {
    return Incidence(
      id: id,
      rentalId: 'r-$id',
      rentalTitle: 'Renta $id',
      type: IncidenceType.damage,
      description: 'Descripción',
      reportedBy: 'Usuario',
      createdAt: createdAt,
      status: status,
    );
  }

  test('HU-47 agrega usuarios, rentas, ingresos e incidencias', () {
    final metrics = DashboardMetrics.calculate(
      users: users,
      rentals: [
        rental(
          id: '1',
          start: DateTime(2026, 1, 15),
          amount: 500,
          paidAt: DateTime(2026, 1, 16),
        ),
        rental(id: '2', start: DateTime(2026, 1, 20), amount: 300),
        rental(
          id: '3',
          start: DateTime(2026, 1, 1),
          amount: 1000,
          paidAt: DateTime(2026, 1, 1),
        ),
      ],
      incidences: [
        incidence(id: '1', createdAt: DateTime(2026, 1, 16)),
        incidence(
          id: '2',
          createdAt: DateTime(2026, 1, 18),
          status: IncidenceStatus.resolved,
        ),
        incidence(id: '3', createdAt: DateTime(2025, 12, 30)),
      ],
      range: MetricsRange(
        start: DateTime(2026, 1, 10),
        end: DateTime(2026, 1, 25),
      ),
      now: now,
    );

    expect(metrics.users, 3);
    expect(metrics.rentals, 2);
    expect(metrics.income, 500);
    expect(metrics.incidences, 2);
    expect(metrics.openIncidences, 1);
  });

  test('HU-47 separa rentas e ingresos por fecha en la tendencia', () {
    final metrics = DashboardMetrics.calculate(
      users: users,
      rentals: [
        rental(
          id: '1',
          start: DateTime(2026, 1, 15),
          amount: 500,
          paidAt: DateTime(2026, 1, 16),
        ),
      ],
      incidences: const [],
      range: MetricsRange(
        start: DateTime(2026, 1, 15),
        end: DateTime(2026, 1, 16),
      ),
      now: now,
    );

    expect(metrics.trend, hasLength(2));
    expect(metrics.trend[0].rentals, 1);
    expect(metrics.trend[0].income, 0);
    expect(metrics.trend[1].rentals, 0);
    expect(metrics.trend[1].income, 500);
  });

  test('HU-47 usa los últimos 30 días cuando no hay filtro', () {
    final metrics = DashboardMetrics.calculate(
      users: users,
      rentals: [
        rental(id: 'reciente', start: DateTime(2026, 1, 30)),
        rental(id: 'viejo', start: DateTime(2025, 10, 30)),
      ],
      incidences: const [],
      now: now,
    );

    expect(metrics.rentals, 1);
    expect(metrics.trend, hasLength(30));
  });
}
