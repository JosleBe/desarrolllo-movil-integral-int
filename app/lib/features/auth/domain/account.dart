/// Sesión abierta en un dispositivo (HU-30).
class ActiveSession {
  const ActiveSession({
    required this.id,
    required this.device,
    required this.createdAt,
    required this.lastAccessAt,
    this.isCurrent = false,
  });

  final String id;
  final String device;
  final DateTime createdAt;
  final DateTime lastAccessAt;
  final bool isCurrent;

  ActiveSession copyWith({bool? isCurrent}) => ActiveSession(
    id: id,
    device: device,
    createdAt: createdAt,
    lastAccessAt: lastAccessAt,
    isCurrent: isCurrent ?? this.isCurrent,
  );

  @override
  bool operator ==(Object other) => other is ActiveSession && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

enum AppNotificationType {
  approved('Aprobada'),
  rejected('Rechazada'),
  payment('Pago'),
  returned('Devolución'),
  credit('Crédito'),
  lateFee('Cargo por retraso'),
  moderation('Moderación'),
  other('Aviso');

  const AppNotificationType(this.label);
  final String label;
}

/// Aviso interno mostrado al usuario (HU-27: motivo de la moderación).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    this.isRead = false,
    this.type,
    this.targetId,
  });

  final String id;
  final String title;
  final String message;
  final DateTime createdAt;
  final bool isRead;
  final AppNotificationType? type;
  final String? targetId;

  AppNotification copyWith({bool? isRead}) => AppNotification(
    id: id,
    title: title,
    message: message,
    createdAt: createdAt,
    isRead: isRead ?? this.isRead,
    type: type,
    targetId: targetId,
  );

  @override
  bool operator ==(Object other) => other is AppNotification && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
