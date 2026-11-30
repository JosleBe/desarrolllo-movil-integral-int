import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/account.dart';
import '../../domain/auth_repository.dart';
import 'auth_controller.dart';

/// El controlador de cuenta reutiliza exactamente el mismo repositorio que
/// la sesión (mismo mock en memoria o misma instancia de la API).
final accountRepositoryProvider = Provider<AuthRepository>((ref) {
  return ref.watch(authRepositoryProvider);
});

/// Sesiones abiertas (HU-30).
final sessionsProvider = FutureProvider<List<ActiveSession>>((ref) {
  ref.watch(authControllerProvider);
  return ref.watch(accountRepositoryProvider).listSessions();
});

/// Avisos de la cuenta (HU-27).
final notificationsProvider = FutureProvider<List<AppNotification>>((ref) {
  ref.watch(authControllerProvider);
  return ref.watch(accountRepositoryProvider).listNotifications();
});

/// Cantidad de avisos sin leer para la insignia del AppBar (HU-52).
final unreadNotificationsCountProvider = Provider<int>((ref) {
  final notifications = ref.watch(notificationsProvider);
  return notifications.maybeWhen(
    data: (items) => items.where((item) => !item.isRead).length,
    orElse: () => 0,
  );
});

/// Acciones de seguridad y ciclo de vida de la cuenta.
final accountActionsProvider = Provider<AccountActions>(AccountActions.new);

class AccountActions {
  AccountActions(this._ref);

  final Ref _ref;

  AuthRepository get _repository => _ref.read(accountRepositoryProvider);

  Future<String> requestPasswordReset(String email) =>
      _repository.requestPasswordReset(email: email);

  Future<void> resetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) => _repository.resetPassword(
    email: email,
    token: token,
    newPassword: newPassword,
  );

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => _repository.changePassword(
    currentPassword: currentPassword,
    newPassword: newPassword,
  );

  Future<void> revokeSession(String id) async {
    await _repository.revokeSession(sessionId: id);
    _ref.invalidate(sessionsProvider);
  }

  Future<void> deleteAccount(String password) async {
    await _repository.deleteAccount(password: password);
    await _ref.read(authControllerProvider.notifier).refreshSession();
  }

  Future<void> markNotificationRead(String id) async {
    await _repository.markNotificationRead(notificationId: id);
    _ref.invalidate(notificationsProvider);
  }
}
