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

/// Aviso interno mostrado al usuario (HU-27, HU-52).
enum NotificationType {
  rental('Renta'),
  account('Cuenta'),
  moderation('Moderación'),
  message('Mensaje'),
  system('Sistema'),
  approved('Aprobada'),
  rejected('Rechazada'),
  payment('Pago'),
  returned('Devolución'),
  credit('Crédito'),
  lateFee('Cargo por retraso');

  const NotificationType(this.label);
  final String label;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    this.type = NotificationType.system,
    this.rentalId,
    this.isRead = false,
    this.targetId,
  });

  final String id;
  final String title;
  final String message;
  final DateTime createdAt;
  final NotificationType type;

  /// Renta asociada; el aviso abre su detalle al tocarlo.
  final String? rentalId;
  final bool isRead;
  final String? targetId;

  AppNotification copyWith({bool? isRead}) => AppNotification(
    id: id,
    title: title,
    message: message,
    createdAt: createdAt,
    type: type,
    rentalId: rentalId,
    isRead: isRead ?? this.isRead,
    targetId: targetId,
  );

  @override
  bool operator ==(Object other) => other is AppNotification && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
