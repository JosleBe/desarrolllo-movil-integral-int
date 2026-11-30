import '../domain/report.dart';
import '../domain/report_repository.dart';

class MockReportRepository implements ReportRepository {
  MockReportRepository() {
    _seed();
  }

  final Map<String, Report> _reports = {};
  int _idCounter = 0;

  void _seed() {
    final now = DateTime.now();
    final message = Report(
      id: _nextId(),
      type: ReportType.message,
      targetId: 'msg-seed-1',
      targetLabel: 'Conversación de la renta R-001',
      reason: 'El usuario pidió datos bancarios fuera de la plataforma.',
      reporterId: 'u-maria',
      reporterName: 'María G.',
      createdAt: now.subtract(const Duration(hours: 6)),
    );
    final listing = Report(
      id: _nextId(),
      type: ReportType.listing,
      targetId: 'l-2',
      targetLabel: 'Estuche de dibujo técnico',
      reason: 'Las fotos no corresponden al artículo publicado.',
      reporterId: 'u-carlos',
      reporterName: 'Carlos R.',
      createdAt: now.subtract(const Duration(days: 2)),
      status: ReportStatus.resolved,
    );
    _reports[message.id] = message;
    _reports[listing.id] = listing;
  }

  String _nextId() => 'report-${_idCounter++}';

  @override
  Future<Report> create({
    required ReportType type,
    required String targetId,
    required String targetLabel,
    required String reason,
    required String reporterId,
    required String reporterName,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final trimmed = reason.trim();
    if (trimmed.isEmpty) {
      throw const InvalidReport('Indica el motivo del reporte');
    }
    final report = Report(
      id: _nextId(),
      type: type,
      targetId: targetId,
      targetLabel: targetLabel,
      reason: trimmed,
      reporterId: reporterId,
      reporterName: reporterName,
      createdAt: DateTime.now(),
    );
    _reports[report.id] = report;
    return report;
  }

  @override
  Future<List<Report>> listAll() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return _reports.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<Report> updateStatus({
    required String reportId,
    required ReportStatus status,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final report = _reports[reportId];
    if (report == null) throw const ReportNotFound();
    final updated = report.copyWith(status: status);
    _reports[reportId] = updated;
    return updated;
  }
}
