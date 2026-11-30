import '../domain/report.dart';
import '../domain/report_repository.dart';

class MockReportRepository implements ReportRepository {
  MockReportRepository() {
    final now = DateTime.now();
    _reports.addAll([
      Report(
        id: 'rep-0',
        type: ReportTargetType.publication,
        targetId: 'l-2',
        reporterId: 'u-carlos',
        reason: 'Publicación con información engañosa',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      Report(
        id: 'rep-1',
        type: ReportTargetType.account,
        targetId: 'u-pedro',
        reporterId: 'u-maria',
        reason: 'Comportamiento ofensivo en el chat',
        createdAt: now.subtract(const Duration(days: 1)),
        status: ReportStatus.inReview,
      ),
      Report(
        id: 'rep-2',
        type: ReportTargetType.message,
        targetId: 'm-4',
        reporterId: 'u-demo',
        reason: 'Mensaje con datos personales',
        createdAt: now.subtract(const Duration(hours: 6)),
      ),
    ]);
  }

  final List<Report> _reports = <Report>[];

  int _counter = 3;

  @override
  Future<List<Report>> listAll() async {
    final items = List<Report>.from(_reports)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(items);
  }

  @override
  Future<List<Report>> listByType(ReportTargetType type) async {
    final items = _reports.where((report) => report.type == type).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(items);
  }

  @override
  Future<Report> submit({
    required ReportTargetType type,
    required String targetId,
    required String reporterId,
    required String reason,
  }) async {
    if (reason.trim().isEmpty) throw const ReportReasonRequired();
    if (targetId.trim().isEmpty) throw const ReportNotFound();
    final report = Report(
      id: 'rep-${_counter++}',
      type: type,
      targetId: targetId.trim(),
      reporterId: reporterId,
      reason: reason.trim(),
      createdAt: DateTime.now(),
    );
    _reports.add(report);
    return report;
  }

  @override
  Future<Report> setStatus({
    required String reportId,
    required ReportStatus status,
  }) async {
    final index = _reports.indexWhere((report) => report.id == reportId);
    if (index < 0) throw const ReportNotFound();
    final updated = _reports[index].copyWith(status: status);
    _reports[index] = updated;
    return updated;
  }
}
