import '../../auth/domain/account.dart';
import 'rental.dart';

class NotificationRecord {
  const NotificationRecord({
    required this.id,
    required this.userId,
    required this.title,
    required this.message,
    required this.type,
    required this.targetId,
    required this.createdAt,
    this.isRead = false,
  });

  final String id;
  final String userId;
  final String title;
  final String message;
  final AppNotificationType type;
  final String targetId;
  final DateTime createdAt;
  final bool isRead;

  NotificationRecord copyWith({bool? isRead}) => NotificationRecord(
        id: id,
        userId: userId,
        title: title,
        message: message,
        type: type,
        targetId: targetId,
        createdAt: createdAt,
        isRead: isRead ?? this.isRead,
      );

  AppNotification toAppNotification() => AppNotification(
        id: id,
        title: title,
        message: message,
        createdAt: createdAt,
        isRead: isRead,
        type: type,
        targetId: targetId,
      );
}

class NotificationEventStore {
  final List<NotificationRecord> _records = <NotificationRecord>[];
  int _counter = 0;

  List<NotificationRecord> get records => List.unmodifiable(_records);

  String nextId() => 'rental-notification-${_counter++}';

  void add(NotificationRecord record) {
    if (_records.any((item) => item.id == record.id)) return;
    _records.add(record);
  }

  bool contains(String id) => _records.any((item) => item.id == id);

  void markRead(String id) {
    final index = _records.indexWhere((item) => item.id == id);
    if (index >= 0) {
      _records[index] = _records[index].copyWith(isRead: true);
    }
  }

  void markAllRead(String userId) {
    for (var i = 0; i < _records.length; i++) {
      if (_records[i].userId == userId && !_records[i].isRead) {
        _records[i] = _records[i].copyWith(isRead: true);
      }
    }
  }

  List<NotificationRecord> forUser(String userId) => _records
      .where((item) => item.userId == userId)
      .toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}

abstract interface class NotificationService {
  Future<void> notifyStatus({
    required Rental rental,
    required String message,
    required AppNotificationType type,
  });

  Future<void> notifyPayment({required Rental rental});

  Future<void> notifyReturn({
    required Rental rental,
    required double lateFee,
  });

  Future<void> notifyCredit({
    required Rental rental,
    required double amount,
  });

  Future<void> notifyRenterOnStatusChange({
    required Rental rental,
    required String message,
  });
}

class RecordingNotificationService implements NotificationService {
  const RecordingNotificationService([this.store]);

  final NotificationEventStore? store;

  void _emit({
    required Rental rental,
    required String title,
    required String message,
    required AppNotificationType type,
  }) {
    store?.add(
      NotificationRecord(
        id: store!.nextId(),
        userId: rental.renterId,
        title: title,
        message: message,
        type: type,
        targetId: rental.id,
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<void> notifyStatus({
    required Rental rental,
    required String message,
    required AppNotificationType type,
  }) async {
    _emit(
      rental: rental,
      title: switch (type) {
        AppNotificationType.approved => 'Solicitud aprobada',
        AppNotificationType.rejected => 'Solicitud rechazada',
        _ => 'Actualización de tu renta',
      },
      message: message,
      type: type,
    );
  }

  @override
  Future<void> notifyPayment({required Rental rental}) async {
    _emit(
      rental: rental,
      title: 'Pago confirmado',
      message: 'Tu pago para "${rental.listingTitle}" fue confirmado.',
      type: AppNotificationType.payment,
    );
  }

  @override
  Future<void> notifyReturn({
    required Rental rental,
    required double lateFee,
  }) async {
    _emit(
      rental: rental,
      title: 'Devolución registrada',
      message: lateFee > 0
          ? 'Se registró un cargo por retraso de \$${lateFee.toStringAsFixed(2)}.'
          : 'Tu devolución de "${rental.listingTitle}" fue registrada.',
      type: AppNotificationType.returned,
    );
  }

  @override
  Future<void> notifyCredit({
    required Rental rental,
    required double amount,
  }) async {
    _emit(
      rental: rental,
      title: 'Crédito por cancelación',
      message: 'Se abonaron \$${amount.toStringAsFixed(2)} a tu saldo por la '
          'cancelación de "${rental.listingTitle}".',
      type: AppNotificationType.credit,
    );
  }

  @override
  Future<void> notifyRenterOnStatusChange({
    required Rental rental,
    required String message,
  }) async {
    await notifyStatus(
      rental: rental,
      message: message,
      type: AppNotificationType.other,
    );
  }
}

class MockNotificationService extends RecordingNotificationService {
  const MockNotificationService([super.store]);
}
