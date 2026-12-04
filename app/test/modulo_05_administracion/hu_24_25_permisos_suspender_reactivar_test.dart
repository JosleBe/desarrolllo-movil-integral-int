import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/domain/admin_repositories.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/admin/presentation/user_management_page.dart';
import 'package:sruu/features/auth/domain/auth_repository.dart';
import 'package:sruu/features/auth/domain/user.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';

import '../_support/sruu_test_harness.dart';

Future<User> _laura(ProviderContainer c) async => (await c.read(
  adminUsersProvider.future,
)).firstWhere((u) => u.email == Cuentas.laura.$1);

/// HU-24 · Suspender permisos con justificación (RF-17, RN-02, RN-03).
/// HU-25 · Reactivar permisos (RF-17, RNF-08).
void main() {
  group('HU-24 Suspender permisos con justificación', () {
    group('Unitarias', () {
      test('el repositorio suspende un solo permiso', () async {
        final auth = freshAuthRepository();
        final laura = (await auth.listUsers()).firstWhere(
          (u) => u.email == Cuentas.laura.$1,
        );
        final updated = await auth.setPermission(
          userId: laura.id,
          permission: ManagedPermission.seller,
          active: false,
        );
        expect(updated.permissions.seller, isFalse);
        expect(updated.permissions.renter, isTrue);
      });
    });

    group('Integración', () {
      test('sin motivo no se puede suspender (RN-03)', () async {
        final container = appContainer();
        await signIn(container);
        final laura = await _laura(container);

        await expectLater(
          container
              .read(adminActionsProvider)
              .suspendPermission(
                user: laura,
                permission: ManagedPermission.renter,
                reason: '   ',
              ),
          throwsA(isA<ReasonRequired>()),
        );
        expect((await _laura(container)).permissions.renter, isTrue);
      });

      test('suspende solo el permiso elegido y lo registra', () async {
        final container = appContainer();
        await signIn(container);
        final laura = await _laura(container);

        await container
            .read(adminActionsProvider)
            .suspendPermission(
              user: laura,
              permission: ManagedPermission.renter,
              reason: 'Retrasos reiterados',
            );

        final after = await _laura(container);
        expect(after.permissions.renter, isFalse);
        expect(after.permissions.seller, isTrue, reason: 'RN-02');
        final history = await container.read(
          permissionHistoryProvider(laura.id).future,
        );
        expect(history.first.action, AuditAction.permissionSuspended);
        expect(history.first.reason, 'Retrasos reiterados');
      });

      test('el usuario ve su permiso suspendido y el motivo', () async {
        final container = appContainer();
        await signIn(container);
        final laura = await _laura(container);
        await container
            .read(adminActionsProvider)
            .suspendPermission(
              user: laura,
              permission: ManagedPermission.seller,
              reason: 'Publicación engañosa',
            );

        final me = await switchTo(container, Cuentas.laura);
        expect(me.permissions.seller, isFalse);
        final notices = await container.read(notificationsProvider.future);
        expect(
          notices.any(
            (n) =>
                n.title == 'Permiso de Vendedor suspendido' &&
                n.message.contains('Publicación engañosa'),
          ),
          isTrue,
        );
        final history = await container.read(
          permissionHistoryProvider(me.id).future,
        );
        expect(history.first.reason, 'Publicación engañosa');
      });

      testWidgets('la pantalla pide el motivo antes de suspender', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: UserManagementPage()),
          ),
        );
        await settle(tester);

        await tester.tap(find.text('Suspender').first);
        await settle(tester);
        expect(find.text('Motivo (obligatorio)'), findsOneWidget);
      });
    });
  });

  group('HU-25 Reactivar permisos', () {
    test('Unitarias: reactivar un permiso no toca el otro', () async {
      final auth = freshAuthRepository();
      final pedro = (await auth.listUsers()).firstWhere(
        (u) => u.email == Cuentas.pedro.$1,
      );
      final updated = await auth.setPermission(
        userId: pedro.id,
        permission: ManagedPermission.renter,
        active: true,
      );
      expect(updated.permissions.renter, isTrue);
      expect(updated.permissions.seller, isTrue);
    });

    test(
      'Integración: queda en bitácora con fecha, administrador y motivo',
      () async {
        final container = appContainer();
        final admin = await signIn(container);
        final laura = await _laura(container);
        final actions = container.read(adminActionsProvider);
        await actions.suspendPermission(
          user: laura,
          permission: ManagedPermission.renter,
          reason: 'Sanción',
        );
        final before = DateTime.now();

        await actions.reactivatePermission(
          user: laura,
          permission: ManagedPermission.renter,
          reason: 'Cumplió la sanción',
        );

        expect((await _laura(container)).permissions.renter, isTrue);
        final entries = await container
            .read(auditRepositoryProvider)
            .query(
              const AuditFilters(action: AuditAction.permissionReactivated),
            );
        final entry = entries.first;
        expect(entry.actor, admin.fullName);
        expect(entry.reason, 'Cumplió la sanción');
        expect(entry.timestamp.isBefore(before), isFalse);
        expect(entry.previousState, 'Suspendido');
        expect(entry.newState, 'Activo');
      },
    );

    test('Integración: reactivar también exige motivo', () async {
      final container = appContainer();
      await signIn(container);
      final pedro = (await container.read(
        adminUsersProvider.future,
      )).firstWhere((u) => u.email == Cuentas.pedro.$1);
      await expectLater(
        container
            .read(adminActionsProvider)
            .reactivatePermission(
              user: pedro,
              permission: ManagedPermission.renter,
              reason: '',
            ),
        throwsA(isA<ReasonRequired>()),
      );
      expect(container.read(authControllerProvider).user, isNotNull);
    });
  });
}
