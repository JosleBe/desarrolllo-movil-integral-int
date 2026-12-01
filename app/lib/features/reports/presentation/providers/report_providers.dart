import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/env.dart';
import '../../../../core/network/api_client.dart';
import '../../../admin/domain/audit_entry.dart';
import '../../../admin/presentation/providers/admin_providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../data/api_report_repository.dart';
import '../../data/mock_report_repository.dart';
import '../../domain/report.dart';
import '../../domain/report_repository.dart';

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  if (Env.useApi) return ApiReportRepository(ref.watch(dioProvider));
  return MockReportRepository();
});

final reportsProvider = FutureProvider<List<Report>>((ref) {
  return ref.watch(reportRepositoryProvider).listAll();
});

final reportActionsProvider = Provider<ReportActions>(ReportActions.new);

class ReportActions {
  ReportActions(this._ref);

  final Ref _ref;

  String get _userName =>
      _ref.read(authControllerProvider).user?.fullName ?? 'Usuario';

  Future<Report> submit({
    required ReportType type,
    required String targetId,
    required String targetLabel,
    required String reason,
  }) async {
    final user = _ref.read(authControllerProvider).user;
    if (user == null) {
      throw const InvalidReport('Inicia sesión para reportar');
    }
    final report = await _ref
        .read(reportRepositoryProvider)
        .create(
          type: type,
          targetId: targetId,
          targetLabel: targetLabel,
          reason: reason,
          reporterId: user.id,
          reporterName: user.fullName,
        );
    await _record(
      action: _actionFor(type),
      target: '${type.label}: $targetLabel',
      reason: report.reason,
      newState: ReportStatus.pending.label,
    );
    _ref.invalidate(reportsProvider);
    return report;
  }

  Future<Report> setStatus({
    required Report report,
    required ReportStatus status,
  }) async {
    final updated = await _ref
        .read(reportRepositoryProvider)
        .updateStatus(reportId: report.id, status: status);
    await _record(
      action: status == ReportStatus.resolved
          ? AuditAction.reportResolved
          : AuditAction.reportDismissed,
      target: '${report.type.label}: ${report.targetLabel}',
      reason: report.reason,
      previousState: report.status.label,
      newState: status.label,
    );
    _ref.invalidate(reportsProvider);
    return updated;
  }

  AuditAction _actionFor(ReportType type) {
    return switch (type) {
      ReportType.listing => AuditAction.listingReported,
      ReportType.account => AuditAction.accountReported,
      ReportType.message => AuditAction.messageReported,
    };
  }

  Future<void> _record({
    required AuditAction action,
    required String target,
    required String reason,
    String? previousState,
    String? newState,
  }) async {
    final audit = _ref.read(auditRepositoryProvider);
    await audit.record(
      AuditEntry(
        id: audit.generateId(),
        actor: _userName,
        action: action,
        target: target,
        timestamp: DateTime.now(),
        previousState: previousState,
        newState: newState,
        reason: reason,
      ),
    );
    _ref.invalidate(auditEntriesProvider);
  }
}
