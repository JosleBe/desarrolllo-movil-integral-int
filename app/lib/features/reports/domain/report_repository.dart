import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/auth/presentation/providers/auth_controller.dart';
import '../data/mock_report_repository.dart';
import 'report.dart';

sealed class ReportException implements Exception {
  const ReportException(this.message);

  final String message;

  @override
  String toString() => 'ReportException: $message';
}

class ReportReasonRequired extends ReportException {
  const ReportReasonRequired()
    : super('Escribe el motivo del reporte antes de enviarlo');
}

class ReportNotFound extends ReportException {
  const ReportNotFound() : super('No se encontró el reporte');
}

abstract interface class ReportRepository {
  Future<List<Report>> listAll();

  Future<List<Report>> listByType(ReportTargetType type);

  Future<Report> submit({
    required ReportTargetType type,
    required String targetId,
    required String reporterId,
    required String reason,
  });

  Future<Report> setStatus({
    required String reportId,
    required ReportStatus status,
  });
}

typedef SubmitReportAction =
    Future<Report> Function({
      required ReportTargetType type,
      required String targetId,
      required String reason,
    });

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  return MockReportRepository();
});

final reportsQueueProvider = FutureProvider<List<Report>>((ref) {
  return ref.watch(reportRepositoryProvider).listAll();
});

final reportsByTypeProvider =
    FutureProvider.family<List<Report>, ReportTargetType>((ref, type) {
      return ref.watch(reportRepositoryProvider).listByType(type);
    });

final submitReportProvider = Provider<SubmitReportAction>((ref) {
  return ({
    required ReportTargetType type,
    required String targetId,
    required String reason,
  }) async {
    final reporterId = ref.read(authControllerProvider).user?.id ?? '';
    final report = await ref
        .read(reportRepositoryProvider)
        .submit(
          type: type,
          targetId: targetId,
          reporterId: reporterId,
          reason: reason,
        );
    ref.invalidate(reportsQueueProvider);
    ref.invalidate(reportsByTypeProvider(type));
    return report;
  };
});

final updateReportStatusProvider =
    Provider<Future<Report> Function(String, ReportStatus)>((ref) {
      return (String reportId, ReportStatus status) async {
        final report = await ref
            .read(reportRepositoryProvider)
            .setStatus(reportId: reportId, status: status);
        ref.invalidate(reportsQueueProvider);
        ref.invalidate(reportsByTypeProvider(report.type));
        return report;
      };
    });
