import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/core/storage/token_storage.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/auth/data/mock_auth_repository.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/reports/data/mock_report_repository.dart';
import 'package:sruu/features/reports/domain/report.dart';
import 'package:sruu/features/reports/domain/report_repository.dart';
import 'package:sruu/features/reports/presentation/providers/report_providers.dart';

void main() {
  test('HU-46 guarda tipo e identificador y llega a la cola', () async {
    final repository = MockReportRepository();
    final before = await repository.listAll();

    final report = await repository.create(
      type: ReportType.account,
      targetId: 'u-sospechoso',
      targetLabel: 'Usuario sospechoso',
      reason: '  Solicita pagos fuera de la plataforma  ',
      reporterId: 'u-demo',
      reporterName: 'Usuario Demo',
    );

    expect(report.type, ReportType.account);
    expect(report.targetId, 'u-sospechoso');
    expect(report.reason, 'Solicita pagos fuera de la plataforma');
    expect(report.status, ReportStatus.pending);

    final after = await repository.listAll();
    expect(after.length, before.length + 1);
    expect(after.first, report);
  });

  test('HU-46 exige motivo y permite resolver o descartar', () async {
    final repository = MockReportRepository();

    expect(
      () => repository.create(
        type: ReportType.listing,
        targetId: 'l-1',
        targetLabel: 'Artículo',
        reason: '   ',
        reporterId: 'u-demo',
        reporterName: 'Usuario Demo',
      ),
      throwsA(isA<InvalidReport>()),
    );

    final pending = (await repository.listAll()).firstWhere(
      (report) => report.isPending,
    );
    final resolved = await repository.updateStatus(
      reportId: pending.id,
      status: ReportStatus.resolved,
    );
    expect(resolved.status, ReportStatus.resolved);
  });

  test('HU-46 registra cada tipo de reporte en la bitácora', () async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    final auth = MockAuthRepository(TokenStorage(const FlutterSecureStorage()));
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(auth)],
    );
    addTearDown(container.dispose);

    await container
        .read(authControllerProvider.notifier)
        .login(email: 'demo@utez.edu.mx', password: 'demo1234');

    final actions = container.read(reportActionsProvider);
    await actions.submit(
      type: ReportType.listing,
      targetId: 'l-1',
      targetLabel: 'Bata',
      reason: 'Fotos falsas',
    );
    await actions.submit(
      type: ReportType.account,
      targetId: 'u-otro',
      targetLabel: 'Otra cuenta',
      reason: 'Lenguaje ofensivo',
    );
    await actions.submit(
      type: ReportType.message,
      targetId: 'm-1',
      targetLabel: 'Mensaje',
      reason: 'Spam',
    );

    final audit = await container.read(auditEntriesProvider.future);
    final actionsRecorded = audit.map((entry) => entry.action).toSet();
    expect(actionsRecorded, contains(AuditAction.listingReported));
    expect(actionsRecorded, contains(AuditAction.accountReported));
    expect(actionsRecorded, contains(AuditAction.messageReported));

    final reports = await container.read(reportsProvider.future);
    expect(reports.length, 5);
  });
}
