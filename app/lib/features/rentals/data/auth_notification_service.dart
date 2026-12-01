import '../../auth/domain/account.dart';
import '../../auth/domain/auth_repository.dart';
import '../domain/notification_service.dart';
import '../domain/rental.dart';

/// Guarda los avisos de cambios de renta en la cuenta del rentador (HU-52).
///
/// Los avisos son de mejor esfuerzo: si el destinatario no existe o el
/// servicio falla, la transición de la renta ya se aplicó y no se revierte.
class AuthNotificationService implements NotificationService {
  const AuthNotificationService(this._authRepository);

  final AuthRepository _authRepository;

  Future<void> _deliver({
    required String userId,
    required Rental rental,
    required String title,
    required String message,
    required NotificationType type,
  }) async {
    try {
      await _authRepository.notifyUser(
        userId: userId,
        title: title,
        message: message,
        type: type,
        rentalId: rental.id,
      );
    } on Exception {
      // Un aviso fallido no debe romper el flujo de la renta.
    }
  }

  Future<void> _notify({
    required Rental rental,
    required String title,
    required String message,
    required NotificationType type,
  }) {
    return _deliver(
      userId: rental.renterId,
      rental: rental,
      title: title,
      message: message,
      type: type,
    );
  }

  @override
  Future<void> notifyStatus({
    required Rental rental,
    required String message,
    required NotificationType type,
  }) {
    return _notify(
      rental: rental,
      title: switch (type) {
        NotificationType.approved => 'Solicitud aprobada',
        NotificationType.rejected => 'Solicitud rechazada',
        _ => 'Actualización de tu renta',
      },
      message: message,
      type: type,
    );
  }

  @override
  Future<void> notifyPayment({required Rental rental}) {
    return _notify(
      rental: rental,
      title: 'Pago confirmado',
      message: 'Tu pago para "${rental.listingTitle}" fue confirmado.',
      type: NotificationType.payment,
    );
  }

  @override
  Future<void> notifyReturn({required Rental rental, required double lateFee}) {
    return _notify(
      rental: rental,
      title: 'Devolución registrada',
      message: lateFee > 0
          ? 'Se registró un cargo por retraso de \$${lateFee.toStringAsFixed(2)}.'
          : 'Tu devolución de "${rental.listingTitle}" fue registrada.',
      type: NotificationType.returned,
    );
  }

  @override
  Future<void> notifyCredit({required Rental rental, required double amount}) {
    return _notify(
      rental: rental,
      title: 'Crédito por cancelación',
      message:
          'Se abonaron \$${amount.toStringAsFixed(2)} a tu saldo por la '
          'cancelación de "${rental.listingTitle}".',
      type: NotificationType.credit,
    );
  }

  @override
  Future<void> notifyRenterOnStatusChange({
    required Rental rental,
    required String message,
  }) {
    return _notify(
      rental: rental,
      title: 'Actualización de renta',
      message: message,
      type: NotificationType.rental,
    );
  }

  @override
  Future<void> notifyUser({
    required String userId,
    required Rental rental,
    required String title,
    required String message,
    required NotificationType type,
  }) {
    return _deliver(
      userId: userId,
      rental: rental,
      title: title,
      message: message,
      type: type,
    );
  }
}
