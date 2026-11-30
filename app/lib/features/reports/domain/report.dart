enum ReportTargetType {
  account('Usuario'),
  publication('Publicación'),
  message('Mensaje');

  const ReportTargetType(this.label);

  final String label;
}

enum ReportStatus {
  pending('Pendiente'),
  inReview('En revisión'),
  resolved('Resuelto');

  const ReportStatus(this.label);

  final String label;
}

class Report {
  const Report({
    required this.id,
    required this.type,
    required this.targetId,
    required this.reporterId,
    required this.reason,
    required this.createdAt,
    this.status = ReportStatus.pending,
  });

  final String id;
  final ReportTargetType type;
  final String targetId;
  final String reporterId;
  final String reason;
  final DateTime createdAt;
  final ReportStatus status;

  Report copyWith({ReportStatus? status}) => Report(
    id: id,
    type: type,
    targetId: targetId,
    reporterId: reporterId,
    reason: reason,
    createdAt: createdAt,
    status: status ?? this.status,
  );

  @override
  bool operator ==(Object other) => other is Report && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
