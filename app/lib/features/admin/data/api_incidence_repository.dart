import 'package:dio/dio.dart';

import '../../../core/network/api_json.dart';
import '../domain/admin_repositories.dart';
import '../domain/incidence.dart';

/// Incidencias en el servidor (HU-22, HU-23): al reportar, el servidor pasa
/// la renta a INCIDENCIA, avisa a los involucrados y deja rastro en la
/// bitácora; el Administrador las revisa y resuelve.
class ApiIncidenceRepository implements IncidenceRepository {
  ApiIncidenceRepository(this._dio);

  final Dio _dio;

  @override
  Future<Incidence> report(IncidenceDraft draft) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/rentals/${draft.rentalId}/incidents',
      data: {
        'type': _typeToJson(draft.type),
        'description': draft.description.trim(),
      },
    );
    return incidenceFromJson(res.data!, fallbackTitle: draft.rentalTitle);
  }

  @override
  Future<List<Incidence>> listAll() async {
    final res = await _dio.get<List<dynamic>>('/admin/incidents');
    return ApiJson.list(res.data).map(incidenceFromJson).toList();
  }

  @override
  Future<Incidence> updateStatus({
    required String incidenceId,
    required IncidenceStatus status,
    required String changedBy,
    String? note,
  }) => _patch(incidenceId, {
    'status': switch (status) {
      IncidenceStatus.resolved => 'RESOLVED',
      _ => 'IN_REVIEW',
    },
    'resolution': ?note,
  });

  @override
  Future<Incidence> resolve({
    required String incidenceId,
    required String resolution,
    required String resolvedBy,
  }) => _patch(incidenceId, {
    'status': 'RESOLVED',
    'resolution': resolution.trim(),
  });

  Future<Incidence> _patch(String id, Map<String, dynamic> body) async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/admin/incidents/$id',
      data: body,
    );
    return incidenceFromJson(res.data!);
  }

  static String _typeToJson(IncidenceType type) => switch (type) {
    IncidenceType.damage => 'DAMAGE',
    IncidenceType.delay => 'DELAY',
    IncidenceType.missing => 'MISSING',
    IncidenceType.notDelivered => 'NOT_DELIVERED',
  };

  static Incidence incidenceFromJson(
    Map<String, dynamic> json, {
    String? fallbackTitle,
  }) {
    return Incidence(
      id: ApiJson.text(json['id']),
      rentalId: ApiJson.text(json['rentalId']),
      rentalTitle:
          ApiJson.textOrNull(json['rentalTitle']) ?? fallbackTitle ?? 'Renta',
      type: switch (ApiJson.text(json['type'])) {
        'DELAY' => IncidenceType.delay,
        'MISSING' => IncidenceType.missing,
        'NOT_DELIVERED' => IncidenceType.notDelivered,
        _ => IncidenceType.damage,
      },
      description: ApiJson.text(json['description']),
      reportedBy: ApiJson.text(json['reporterName'], 'Usuario'),
      createdAt: ApiJson.date(json['createdAt']) ?? DateTime.now(),
      status: switch (ApiJson.text(json['status'])) {
        'IN_REVIEW' => IncidenceStatus.inReview,
        'RESOLVED' => IncidenceStatus.resolved,
        _ => IncidenceStatus.open,
      },
      resolution: ApiJson.textOrNull(json['resolution']),
      resolvedAt: ApiJson.date(json['resolvedAt']),
    );
  }
}
