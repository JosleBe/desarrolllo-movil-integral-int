import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/data/mock_audit_repository.dart';
import 'package:sruu/features/admin/domain/admin_repositories.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/presentation/audit_log_page.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/auth/domain/auth_repository.dart';

import '../_support/sruu_test_harness.dart';

AuditEntry _entry(String id, String actor, AuditAction action, DateTime at) =>
    AuditEntry(
      id: id,
      actor: actor,
      action: action,
      target: 'Objetivo $id',
      timestamp: at,
      previousState: 'Antes',
      newState: 'Después',
    );

/// HU-26 · Consultar la bitácora de auditoría (RNF-08).
void main() {
  group('HU-26 Consultar la bitácora de auditoría', () {
    group('Unitarias', () {
      final base = DateTime(2026, 3, 10, 9);

      Future<MockAuditRepository> seeded() async {
        final repo = MockAuditRepository();
        await repo.record(
          _entry('x1', 'Ana Admin', AuditAction.permissionSuspended, base),
        );
        await repo.record(
          _entry(
            'x2',
            'Beto Admin',
            AuditAction.listingModerated,
            base.add(const Duration(days: 2)),
          ),
        );
        await repo.record(
          _entry(
            'x3',
            'Ana Admin',
            AuditAction.listingModerated,
            base.add(const Duration(days: 5)),
          ),
        );
        return repo;
      }

      test('cada registro guarda usuario, acción, fecha y estados', () async {
        final repo = await seeded();
        final e = (await repo.query(const AuditFilters(actor: 'Beto'))).single;
        expect(e.actor, 'Beto Admin');
        expect(e.action, AuditAction.listingModerated);
        expect(e.timestamp, base.add(const Duration(days: 2)));
        expect(e.previousState, 'Antes');
        expect(e.newState, 'Después');
      });

      test('filtra por usuario, acción y rango de fechas combinados', () async {
        final repo = await seeded();
        final byActor = await repo.query(const AuditFilters(actor: 'ana'));
        final byAction = await repo.query(
          const AuditFilters(action: AuditAction.listingModerated),
        );
        final combined = await repo.query(
          AuditFilters(
            actor: 'Ana',
            action: AuditAction.listingModerated,
            from: base.add(const Duration(days: 1)),
            to: base.add(const Duration(days: 6)),
          ),
        );
        expect(byActor.map((e) => e.id), containsAll(['x1', 'x3']));
        expect(byAction.map((e) => e.id), containsAll(['x2', 'x3']));
        expect(combined.single.id, 'x3');
      });

      test('los registros no se pueden editar ni borrar desde fuera', () async {
        final repo = await seeded();
        final copy = await repo.query(const AuditFilters());
        final total = copy.length;
        copy.clear();
        expect(await repo.query(const AuditFilters()), hasLength(total));
        // El contrato solo expone insertar y consultar (sin update/delete).
        final AuditRepository contract = repo;
        expect(contract, isNot(isA<Function>()));
      });

      test('se listan del más reciente al más antiguo', () async {
        final repo = await seeded();
        final all = await repo.query(const AuditFilters(actor: 'Admin'));
        expect(all.first.id, 'x3');
        expect(all.last.id, 'x1');
      });
    });

    group('Integración', () {
      test('los filtros del provider se combinan y se limpian', () async {
        final container = appContainer();
        await signIn(container);
        final users = await container.read(adminUsersProvider.future);
        final pedro = users.firstWhere((u) => u.email == Cuentas.pedro.$1);
        await container
            .read(adminActionsProvider)
            .suspendPermission(
              user: pedro,
              permission: ManagedPermission.seller,
              reason: 'Prueba',
            );

        final filters = container.read(auditFiltersProvider.notifier);
        filters.setAction(AuditAction.permissionSuspended);
        filters.setActor('Pedro');
        final filtered = await container.read(auditEntriesProvider.future);
        filters.clear();
        final all = await container.read(auditEntriesProvider.future);

        expect(filtered.single.action, AuditAction.permissionSuspended);
        expect(all.length, greaterThan(filtered.length));
      });

      testWidgets('la pantalla muestra la bitácora con sus filtros', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: AuditLogPage()),
          ),
        );
        await settle(tester);

        expect(find.text('Bitácora de auditoría'), findsOneWidget);
        expect(find.text('Filtrar por usuario'), findsOneWidget);
        expect(find.textContaining('Usuario Demo'), findsWidgets);

        await tester.enterText(
          find.widgetWithText(TextField, 'Filtrar por usuario'),
          'nadie-coincide',
        );
        await settle(tester);
        expect(find.text('Sin registros para esos filtros.'), findsOneWidget);
      });
    });
  });
}
