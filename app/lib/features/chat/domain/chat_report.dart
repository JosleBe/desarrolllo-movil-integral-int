/// Reporte de un mensaje sospechoso (HU-42, HU-46).
class ChatReport {
  const ChatReport({
    required this.id,
    required this.messageId,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final String messageId;
  final String reason;
  final DateTime createdAt;
}
