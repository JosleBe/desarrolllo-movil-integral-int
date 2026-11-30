import '../../auth/domain/account.dart';
import '../../auth/domain/auth_repository.dart';
import '../domain/notification_service.dart';
import '../domain/rental.dart';

/// Guarda los avisos de cambios de renta en la cuenta del rentador (HU-52).
class AuthNotificationService implements NotificationService {
  const AuthNotificationService(this._authRepository);

  final AuthRepository _authRepository;

  @override
  Future<void> notifyRenterOnStatusChange({
    required Rental rental,
    required String message,
  }) {
    return _authRepository.notifyUser(
      userId: rental.renterId,
      title: 'Actualización de renta',
      message: message,
      type: NotificationType.rental,
      rentalId: rental.id,
    );
  }
}
