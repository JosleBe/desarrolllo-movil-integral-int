import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/reports/data/mock_report_repository.dart';
import 'package:sruu/features/reports/domain/report.dart';
import 'package:sruu/features/reports/domain/report_repository.dart';

void main() {
  late MockReportRepository repository;

  setUp(() => repository = MockReportRepository());

  test('registra reportes de usuario, publicación y mensaje', () async {
    final before = await repository.listAll();

    for (final type in ReportTargetType.values) {
      final report = await repository.submit(
        type: type,
        targetId: 'target-${type.name}',
        reporterId: 'u-demo',
        reason: 'Motivo ${type.label}',
      );

      expect(report.type, type);
      expect(report.targetId, 'target-${type.name}');
      final byType = await repository.listByType(type);
      expect(byType.map((item) => item.id), contains(report.id));
    }

    final after = await repository.listAll();
    expect(after.length, before.length + ReportTargetType.values.length);
  });

  test('valida el motivo y permite actualizar el estado', () async {
    expect(
      repository.submit(
        type: ReportTargetType.account,
        targetId: 'u-otro',
        reporterId: 'u-demo',
        reason: '   ',
      ),
      throwsA(isA<ReportReasonRequired>()),
    );

    final updated = await repository.setStatus(
      reportId: 'rep-0',
      status: ReportStatus.resolved,
    );

    expect(updated.status, ReportStatus.resolved);
    expect(
      repository.setStatus(reportId: 'rep-404', status: ReportStatus.pending),
      throwsA(isA<ReportNotFound>()),
    );
  });
}
