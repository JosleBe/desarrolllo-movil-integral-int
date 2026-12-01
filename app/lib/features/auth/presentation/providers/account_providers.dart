import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/connectivity_providers.dart';
import '../../../rentals/domain/notification_service.dart';
import '../../../rentals/presentation/providers/rentals_providers.dart';
import '../../domain/account.dart';
import '../../domain/auth_exception.dart';
import '../../domain/auth_repository.dart';
import 'auth_controller.dart';

/// El controlador de cuenta reutiliza exactamente el mismo repositorio que
/// la sesión (mismo mock en memoria o misma instancia de la API).
final accountRepositoryProvider = Provider<AuthRepository>((ref) {
  return ref.watch(authRepositoryProvider);
});

final notificationEventStoreProvider = Provider<NotificationEventStore>((ref) {
  return NotificationEventStore();
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return RecordingNotificationService(
    ref.watch(notificationEventStoreProvider),
  );
});

/// Sesiones abiertas (HU-30).
final sessionsProvider = FutureProvider<List<ActiveSession>>((ref) {
  ref.watch(authControllerProvider);
  return ref.watch(accountRepositoryProvider).listSessions();
});

/// Avisos de la cuenta (HU-27, HU-41, HU-52).
final notificationsProvider = FutureProvider<List<AppNotification>>((
  ref,
) async {
  ref.watch(reconnectTickProvider);
  final user = ref.watch(authControllerProvider).user;
  final repository = ref.watch(accountRepositoryProvider);
  final store = ref.watch(notificationEventStoreProvider);
  if (user == null) return const <AppNotification>[];

  final fromRentals = store
      .forUser(user.id)
      .map((record) => record.toAppNotification())
      .toList();
  final fromAccount = await repository.listNotifications();
  final all = <AppNotification>[...fromRentals, ...fromAccount]
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return all;
});

/// Cantidad de avisos sin leer, usada por el badge del shell (HU-52).
final unreadNotificationsProvider = Provider<int>((ref) {
  final notifications = ref.watch(notificationsProvider).value ?? const [];
  return notifications.where((item) => !item.isRead).length;
});

/// Marca un aviso como leído, tanto en el repositorio como en el registro
/// local de avisos de rentas.
final markNotificationReadProvider = Provider<Future<void> Function(String)>((
  ref,
) {
  return (id) => ref.read(accountActionsProvider).markNotificationRead(id);
});

/// Marca todos los avisos de la cuenta como leídos.
final markAllNotificationsReadProvider = Provider<Future<void> Function()>((
  ref,
) {
  return () => ref.read(accountActionsProvider).markAllNotificationsRead();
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

  NotificationEventStore get _notificationStore =>
      _ref.read(notificationEventStoreProvider);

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

  /// Baja de la cuenta (HU-31). No procede si el usuario participa en rentas
  /// activas o con incidencia abierta.
  Future<void> deleteAccount(String password) async {
    final user = _ref.read(authControllerProvider).user;
    if (user != null &&
        await _ref
            .read(rentalRepositoryProvider)
            .hasOpenRentalsForUser(user.id)) {
      throw const AccountDeletionBlocked();
    }
    await _repository.deleteAccount(password: password);
    await _ref.read(authControllerProvider.notifier).refreshSession();
  }

  Future<void> markNotificationRead(String id) async {
    if (_notificationStore.contains(id)) {
      _notificationStore.markRead(id);
    } else {
      await _repository.markNotificationRead(notificationId: id);
    }
    _ref.invalidate(notificationsProvider);
  }

  Future<void> markAllNotificationsRead() async {
    final items = await _ref.read(notificationsProvider.future);
    for (final notification in items.where((item) => !item.isRead)) {
      if (_notificationStore.contains(notification.id)) {
        _notificationStore.markRead(notification.id);
      } else {
        await _repository.markNotificationRead(notificationId: notification.id);
      }
    }
    _ref.invalidate(notificationsProvider);
  }
}
