enum ReportType {
  listing('Publicación'),
  account('Cuenta'),
  message('Mensaje');

  const ReportType(this.label);

  final String label;
}

enum ReportStatus {
  pending('Pendiente'),
  resolved('Resuelta'),
  dismissed('Descartada');

  const ReportStatus(this.label);

  final String label;
}

class Report {
  const Report({
    required this.id,
    required this.type,
    required this.targetId,
    required this.targetLabel,
    required this.reason,
    required this.reporterId,
    required this.reporterName,
    required this.createdAt,
    this.status = ReportStatus.pending,
  });

  final String id;
  final ReportType type;
  final String targetId;
  final String targetLabel;
  final String reason;
  final String reporterId;
  final String reporterName;
  final DateTime createdAt;
  final ReportStatus status;

  bool get isPending => status == ReportStatus.pending;

  Report copyWith({ReportStatus? status}) {
    return Report(
      id: id,
      type: type,
      targetId: targetId,
      targetLabel: targetLabel,
      reason: reason,
      reporterId: reporterId,
      reporterName: reporterName,
      createdAt: createdAt,
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) => other is Report && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
