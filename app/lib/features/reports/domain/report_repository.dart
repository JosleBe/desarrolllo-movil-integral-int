import 'report.dart';

sealed class ReportException implements Exception {
  const ReportException(this.message);

  final String message;

  @override
  String toString() => 'ReportException: $message';
}

class InvalidReport extends ReportException {
  const InvalidReport(super.message);
}

class ReportNotFound extends ReportException {
  const ReportNotFound() : super('No existe ese reporte');
}

abstract interface class ReportRepository {
  Future<Report> create({
    required ReportType type,
    required String targetId,
    required String targetLabel,
    required String reason,
    required String reporterId,
    required String reporterName,
  });

  Future<List<Report>> listAll();

  Future<Report> updateStatus({
    required String reportId,
    required ReportStatus status,
  });
}
