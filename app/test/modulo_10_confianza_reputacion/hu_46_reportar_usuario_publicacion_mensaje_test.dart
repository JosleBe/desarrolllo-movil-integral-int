import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/domain/admin_repositories.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/reports/data/mock_report_repository.dart';
import 'package:sruu/features/reports/domain/report.dart';
import 'package:sruu/features/reports/domain/report_repository.dart';
import 'package:sruu/features/reports/presentation/providers/report_providers.dart';
import 'package:sruu/features/reviews/presentation/user_profile_page.dart';

import '../_support/sruu_test_harness.dart';

/// HU-46 · Reportar usuario, publicación o mensaje (RNF-08).
void main() {
  group('HU-46 Reportar usuario, publicación o mensaje', () {
    group('Unitarias', () {
      test('guarda tipo, objetivo y motivo, pendiente de moderación', () async {
        final repo = MockReportRepository();
        for (final type in ReportType.values) {
          final report = await repo.create(
            type: type,
            targetId: 'id-${type.name}',
            targetLabel: 'Objetivo',
            reason: '  Motivo ${type.name} ',
            reporterId: 'u-r',
            reporterName: 'R',
          );
          expect(report.type, type);
          expect(report.reason, 'Motivo ${type.name}');
          expect(report.isPending, isTrue);
        }
        final all = await repo.listAll();
        expect(all.where((r) => r.reporterId == 'u-r'), hasLength(3));
      });

      test('el motivo es obligatorio', () async {
        await expectLater(
          MockReportRepository().create(
            type: ReportType.account,
            targetId: 'u-x',
            targetLabel: 'X',
            reason: ' ',
            reporterId: 'u-r',
            reporterName: 'R',
          ),
          throwsA(isA<InvalidReport>()),
        );
      });
    });

    group('Integración', () {
      test(
        'cada reporte llega a la cola y a la bitácora con su tipo',
        () async {
          final container = appContainer();
          await signIn(container);
          final actions = container.read(reportActionsProvider);
          await actions.submit(
            type: ReportType.listing,
            targetId: 'l-3',
            targetLabel: 'Multímetro digital',
            reason: 'Fotos falsas',
          );
          await actions.submit(
            type: ReportType.account,
            targetId: 'u-pedro',
            targetLabel: 'Pedro S.',
            reason: 'Suplantación',
          );

          final queue = await container.read(reportsProvider.future);
          expect(
            queue.where((r) => r.isPending).map((r) => r.targetId),
            containsAll(['l-3', 'u-pedro']),
          );
          final audit = await container
              .read(auditRepositoryProvider)
              .query(const AuditFilters());
          final actions2 = audit.map((e) => e.action);
          expect(actions2, contains(AuditAction.listingReported));
          expect(actions2, contains(AuditAction.accountReported));
        },
      );

      test('la moderación resuelve o descarta y lo registra', () async {
        final container = appContainer();
        await signIn(container);
        final report = await container
            .read(reportActionsProvider)
            .submit(
              type: ReportType.listing,
              targetId: 'l-0',
              targetLabel: 'Calculadora',
              reason: 'Spam',
            );
        final dismissed = await container
            .read(reportActionsProvider)
            .setStatus(report: report, status: ReportStatus.dismissed);
        expect(dismissed.status, ReportStatus.dismissed);
        final audit = await container
            .read(auditRepositoryProvider)
            .query(const AuditFilters(action: AuditAction.reportDismissed));
        expect(audit, isNotEmpty);
      });

      testWidgets('el perfil ofrece "Reportar cuenta" con motivo', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: UserProfilePage(userId: 'u-pedro', displayName: 'Pedro S.'),
            ),
          ),
        );
        await settle(tester);

        await tester.tap(find.byTooltip('Reportar cuenta'));
        await settle(tester);
        expect(find.text('Reportar cuenta'), findsWidgets);
        await tester.enterText(
          find.widgetWithText(TextField, 'Motivo del reporte'),
          'Perfil falso',
        );
        await tester.tap(find.text('Enviar reporte'));
        await settle(tester);

        final reports = await tester.runAsync(
          () => container.read(reportRepositoryProvider).listAll(),
        );
        expect(
          reports!.any(
            (r) => r.type == ReportType.account && r.reason == 'Perfil falso',
          ),
          isTrue,
        );
      });
    });
  });
}
