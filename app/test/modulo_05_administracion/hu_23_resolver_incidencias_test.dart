import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/data/mock_audit_repository.dart';
import 'package:sruu/features/admin/data/mock_incidence_repository.dart';
import 'package:sruu/features/admin/domain/admin_repositories.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/domain/incidence.dart';
import 'package:sruu/features/admin/presentation/incidences_page.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';

import '../_support/sruu_test_harness.dart';

const _draft = IncidenceDraft(
  rentalId: 'r-0',
  rentalTitle: 'Calculadora científica Casio fx-991',
  type: IncidenceType.missing,
  description: 'Falta el estuche',
  reportedBy: 'Recepción',
);

/// HU-23 · Resolver incidencias (RF-16, RNF-08).
void main() {
  group('HU-23 Resolver incidencias', () {
    group('Unitarias', () {
      test('cambiar estado y resolver deja rastro en la bitácora', () async {
        final audit = MockAuditRepository();
        final repo = MockIncidenceRepository(MockRentalRepository(), audit);
        final created = await repo.report(_draft);

        final inReview = await repo.updateStatus(
          incidenceId: created.id,
          status: IncidenceStatus.inReview,
          changedBy: 'Admin',
        );
        final resolved = await repo.resolve(
          incidenceId: created.id,
          resolution: ' Se repuso el estuche ',
          resolvedBy: 'Admin',
        );

        expect(inReview.status, IncidenceStatus.inReview);
        expect(resolved.status, IncidenceStatus.resolved);
        expect(resolved.resolution, 'Se repuso el estuche');
        expect(resolved.resolvedAt, isNotNull);
        expect(resolved.isOpen, isFalse);

        final entries = await audit.query(const AuditFilters());
        final actions = entries.map((e) => e.action).toList();
        expect(actions, contains(AuditAction.incidenceUpdated));
        expect(actions, contains(AuditAction.incidenceResolved));
        final last = entries.firstWhere(
          (e) =>
              e.action == AuditAction.incidenceResolved &&
              e.target.contains(created.id),
        );
        expect(last.previousState, 'En revisión');
        expect(last.newState, 'Resuelta');
      });
    });

    group('Integración', () {
      test('el Administrador resuelve y la bitácora se refresca', () async {
        final container = appContainer();
        await signIn(container);
        final actions = container.read(adminActionsProvider);
        await actions.reportIncidence(_draft);
        final incidence = (await container.read(
          incidencesProvider.future,
        )).single;
        final before = await auditCount(container);

        await actions.updateIncidenceStatus(
          incidenceId: incidence.id,
          status: IncidenceStatus.inReview,
        );
        await actions.resolveIncidence(
          incidenceId: incidence.id,
          resolution: 'Acuerdo entre partes',
        );

        expect(await auditCount(container), before + 2);
        final updated = (await container.read(
          incidencesProvider.future,
        )).single;
        expect(updated.status, IncidenceStatus.resolved);
      });

      testWidgets('el detalle muestra evidencia e historial de la renta', (
        tester,
      ) async {
        final container = appContainer();
        late String id;
        await tester.runAsync(() async {
          await signIn(container);
          await container.read(adminActionsProvider).reportIncidence(_draft);
          id = (await container.read(incidencesProvider.future)).single.id;
        });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(home: IncidenceDetailPage(incidenceId: id)),
          ),
        );
        await settle(tester);

        expect(find.text('Evidencia'), findsOneWidget);
        expect(find.text('Falta el estuche'), findsOneWidget);
        expect(find.text('Renta involucrada'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Registrar resolución'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Historial de la renta'), findsOneWidget);
      });
    });
  });
}
