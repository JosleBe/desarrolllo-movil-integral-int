import 'package:dio/dio.dart';

import '../../../core/network/api_json.dart';
import '../domain/report.dart';
import '../domain/report_repository.dart';

/// Reportes en el servidor (HU-46): llegan a la cola de moderación de los
/// Administradores y quedan en la bitácora.
class ApiReportRepository implements ReportRepository {
  ApiReportRepository(this._dio);

  final Dio _dio;

  @override
  Future<Report> create({
    required ReportType type,
    required String targetId,
    required String targetLabel,
    required String reason,
    required String reporterId,
    required String reporterName,
  }) => _guard(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/reports',
      data: {
        'type': switch (type) {
          ReportType.listing => 'PUBLICATION',
          ReportType.account => 'ACCOUNT',
          ReportType.message => 'MESSAGE',
        },
        'targetId': targetId,
        'targetLabel': targetLabel,
        'reason': reason.trim(),
      },
    );
    return reportFromJson(res.data!);
  });

  @override
  Future<List<Report>> listAll() => _guard(() async {
    final res = await _dio.get<List<dynamic>>('/admin/reports');
    return ApiJson.list(res.data).map(reportFromJson).toList();
  });

  @override
  Future<Report> updateStatus({
    required String reportId,
    required ReportStatus status,
  }) => _guard(() async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/admin/reports/$reportId',
      data: {'status': status == ReportStatus.resolved ? 'RESOLVED' : 'DISMISSED'},
    );
    return reportFromJson(res.data!);
  });

  static Report reportFromJson(Map<String, dynamic> json) {
    final type = switch (ApiJson.text(json['type'])) {
      'ACCOUNT' => ReportType.account,
      'MESSAGE' => ReportType.message,
      _ => ReportType.listing,
    };
    return Report(
      id: ApiJson.text(json['id']),
      type: type,
      targetId: ApiJson.text(json['targetId']),
      targetLabel:
          ApiJson.textOrNull(json['targetLabel']) ??
          '${type.label} ${ApiJson.text(json['targetId'])}',
      reason: ApiJson.text(json['reason']),
      reporterId: ApiJson.text(json['reporterId']),
      reporterName: ApiJson.text(json['reporterName'], 'Usuario'),
      createdAt: ApiJson.date(json['createdAt']) ?? DateTime.now(),
      status: switch (ApiJson.text(json['status'])) {
        'RESOLVED' => ReportStatus.resolved,
        'DISMISSED' => ReportStatus.dismissed,
        _ => ReportStatus.pending,
      },
    );
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) throw const ReportNotFound();
      throw InvalidReport(
        ApiJson.isNetwork(e)
            ? ApiJson.networkMessage
            : ApiJson.errorMessage(e) ?? 'No pudimos enviar el reporte.',
      );
    }
  }
}
