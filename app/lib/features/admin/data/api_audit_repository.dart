import 'package:dio/dio.dart';

import '../../../core/network/api_json.dart';
import '../domain/admin_repositories.dart';
import '../domain/audit_entry.dart';

/// Bitácora del servidor (HU-26, RNF-08). El servidor registra cada acción
/// crítica al ejecutarla, así que [record] no envía nada: la app no puede
/// escribir ni editar la bitácora.
class ApiAuditRepository implements AuditRepository {
  ApiAuditRepository(this._dio);

  final Dio _dio;
  int _counter = 0;

  @override
  Future<void> record(AuditEntry entry) async {}

  @override
  String generateId() => 'local-${_counter++}';

  @override
  Future<List<AuditEntry>> query(AuditFilters filters) async {
    final res = await _dio.get<List<dynamic>>(
      '/admin/audit',
      queryParameters: {
        if (filters.actor != null && filters.actor!.trim().isNotEmpty)
          'actor': filters.actor!.trim(),
        if (filters.from != null) 'from': _day(filters.from!),
        if (filters.to != null) 'to': _day(filters.to!),
      },
    );
    return ApiJson.list(res.data)
        .map(entryFromJson)
        .where((e) => filters.action == null || e.action == filters.action)
        .toList();
  }

  static String _day(DateTime value) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)}';
  }

  static AuditEntry entryFromJson(Map<String, dynamic> json) {
    final targetType = ApiJson.text(json['targetType']);
    final targetId = ApiJson.textOrNull(json['targetId']);
    return AuditEntry(
      id: ApiJson.text(json['id']),
      actor: ApiJson.text(json['actorName'], 'Sistema'),
      action: actionFromJson(json['action']),
      target: targetId == null ? targetType : '$targetType · $targetId',
      timestamp: ApiJson.date(json['createdAt']) ?? DateTime.now(),
      previousState: ApiJson.textOrNull(json['previousState']),
      newState: ApiJson.textOrNull(json['newState']),
      reason: ApiJson.textOrNull(json['reason']),
      subjectId: targetType == 'USER' ? targetId : null,
    );
  }

  /// Acciones del servidor agrupadas en las categorías de la app.
  static AuditAction actionFromJson(Object? value) =>
      switch (ApiJson.text(value)) {
        'PERMISSION_SUSPENDED' => AuditAction.permissionSuspended,
        'PERMISSION_REACTIVATED' => AuditAction.permissionReactivated,
        'INCIDENT_RESOLVED' => AuditAction.incidenceResolved,
        'INCIDENT_UPDATED' => AuditAction.incidenceUpdated,
        'INCIDENT_REPORTED' => AuditAction.incidenceReported,
        'LISTING_MODERATED' => AuditAction.listingModerated,
        'CATEGORY_CREATED' => AuditAction.categoryCreated,
        'CATEGORY_UPDATED' => AuditAction.categoryUpdated,
        'CATEGORY_DEACTIVATED' => AuditAction.categoryDeactivated,
        'CATEGORY_REACTIVATED' => AuditAction.categoryReactivated,
        'MESSAGE_REPORTED' => AuditAction.messageReported,
        'REPORT_CREATED' => AuditAction.listingReported,
        'REPORT_RESOLVED' => AuditAction.reportResolved,
        'CREDIT_GRANTED' || 'CREDIT_USED' => AuditAction.creditMovement,
        'LISTING_CREATED' ||
        'LISTING_UPDATED' ||
        'LISTING_STATUS_CHANGED' ||
        'LISTING_DELETED' => AuditAction.listingChanged,
        'REVIEW_CREATED' || 'REVIEW_REPLIED' => AuditAction.reviewActivity,
        _ => AuditAction.rentalChanged,
      };
}
