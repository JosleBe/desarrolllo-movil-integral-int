import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/domain/dashboard_metrics.dart';
import 'package:sruu/features/admin/domain/incidence.dart';
import 'package:sruu/features/admin/presentation/dashboard_page.dart';
import 'package:sruu/features/admin/presentation/providers/dashboard_providers.dart';
import 'package:sruu/features/auth/domain/user.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/rentals/domain/payment.dart';
import 'package:sruu/features/rentals/domain/rental.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';

import '../_support/sruu_test_harness.dart';

Rental _rental(String id, DateTime start, {double? paid}) => Rental(
  id: id,
  listingId: 'l',
  listingTitle: 'A',
  renterId: 'r',
  renterName: 'R',
  ownerId: 'o',
  ownerName: 'O',
  period: RentalPeriod.day,
  startDate: start,
  endDate: start.add(const Duration(days: 1)),
  amount: paid ?? 10,
  status: paid == null ? RentalStatus.pendingApproval : RentalStatus.confirmed,
  payment: paid == null
      ? null
      : Payment(reference: 'P-$id', amount: paid, paidAt: start),
);

Incidence _incidence(String id, DateTime at, IncidenceStatus status) =>
    Incidence(
      id: id,
      rentalId: 'r',
      rentalTitle: 'A',
      type: IncidenceType.damage,
      description: 'x',
      reportedBy: 'R',
      createdAt: at,
      status: status,
    );

/// HU-47 · Dashboard de métricas.
void main() {
  group('HU-47 Dashboard de métricas', () {
    final d = DateTime(2026, 6, 10);
    final users = [
      const User(id: '1', email: 'a@utez.edu.mx', fullName: 'A'),
      const User(id: '2', email: 'b@utez.edu.mx', fullName: 'B'),
    ];
    final rentals = [
      _rental('a', d, paid: 100),
      _rental('b', d.add(const Duration(days: 1)), paid: 50),
      _rental('c', d.add(const Duration(days: 1))),
      _rental('fuera', d.subtract(const Duration(days: 40)), paid: 999),
    ];
    final incidences = [
      _incidence('i1', d, IncidenceStatus.open),
      _incidence('i2', d, IncidenceStatus.resolved),
    ];

    group('Unitarias', () {
      test('usuarios, rentas, ingresos e incidencias del rango', () {
        final m = DashboardMetrics.calculate(
          users: users,
          rentals: rentals,
          incidences: incidences,
          range: MetricsRange(start: d, end: d.add(const Duration(days: 2))),
        );
        expect(m.users, 2);
        expect(m.rentals, 3);
        expect(m.income, 150);
        expect(m.incidences, 2);
        expect(m.openIncidences, 1);
      });

      test('la tendencia tiene un punto por día con rentas e ingresos', () {
        final m = DashboardMetrics.calculate(
          users: users,
          rentals: rentals,
          incidences: incidences,
          range: MetricsRange(start: d, end: d.add(const Duration(days: 2))),
        );
        expect(m.trend, hasLength(3));
        expect(m.trend[0].income, 100);
        expect(m.trend[1].rentals, 2);
        expect(m.trend[1].income, 50);
        expect(m.trend[2].rentals, 0);
      });

      test('sin rango usa los últimos 30 días', () {
        final m = DashboardMetrics.calculate(
          users: users,
          rentals: rentals,
          incidences: incidences,
          now: d.add(const Duration(days: 1)),
        );
        expect(m.trend, hasLength(30));
        expect(m.income, 150, reason: 'excluye la renta de hace 40 días');
      });
    });

    group('Integración', () {
      test('el provider reacciona al cambiar el rango', () async {
        final container = appContainer();
        await signIn(container);
        final month = await container.read(dashboardMetricsProvider.future);
        final far = DateTime(2020);
        container
            .read(dashboardRangeProvider.notifier)
            .set(
              DateTimeRange(start: far, end: far.add(const Duration(days: 1))),
            );
        final empty = await container.read(dashboardMetricsProvider.future);

        expect(month.users, greaterThan(0));
        expect(month.rentals, greaterThan(0));
        expect(empty.rentals, 0);
        expect(empty.income, 0);
      });

      testWidgets('el dashboard muestra los cuatro indicadores', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: DashboardPage()),
          ),
        );
        await settle(tester);

        for (final label in ['Usuarios', 'Rentas', 'Ingresos', 'Incidencias']) {
          expect(find.text(label), findsWidgets, reason: label);
        }
        expect(tester.takeException(), isNull);
      });
    });
  });
}
