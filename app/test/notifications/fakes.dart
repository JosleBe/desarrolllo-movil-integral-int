import 'package:sruu/features/auth/domain/account.dart';
import 'package:sruu/features/auth/domain/auth_repository.dart';
import 'package:sruu/features/auth/domain/user.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/auth/presentation/providers/auth_state.dart';

class FixedAuthController extends AuthController {
  FixedAuthController(this._user);
  final User _user;
  @override
  AuthState build() => AuthState(user: _user);
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository(this.notifications);

  final List<AppNotification> notifications;
  final List<String> marked = [];

  @override
  Future<RegistrationResult> register({
    required String fullName,
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<User> verifyEmail({required String email, required String token}) =>
      throw UnimplementedError();

  @override
  Future<String> resendVerificationToken({required String email}) =>
      throw UnimplementedError();

  @override
  Future<User> login({required String email, required String password}) =>
      throw UnimplementedError();

  @override
  Future<void> logout() => throw UnimplementedError();

  @override
  Future<User?> currentUser() async => null;

  @override
  Future<User> updateProfile({String? fullName, String? phone}) =>
      throw UnimplementedError();

  @override
  Future<List<User>> listUsers() => throw UnimplementedError();

  @override
  Future<User> setPermission({
    required String userId,
    required ManagedPermission permission,
    required bool active,
  }) => throw UnimplementedError();

  @override
  Future<String> requestPasswordReset({required String email}) =>
      throw UnimplementedError();

  @override
  Future<void> resetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) => throw UnimplementedError();

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => throw UnimplementedError();

  @override
  Future<List<ActiveSession>> listSessions() async => const [];

  @override
  Future<void> revokeSession({required String sessionId}) =>
      throw UnimplementedError();

  @override
  Future<void> deleteAccount({required String password}) =>
      throw UnimplementedError();

  @override
  Future<List<AppNotification>> listNotifications() async =>
      List.unmodifiable(notifications);

  @override
  Future<void> markNotificationRead({required String notificationId}) async {
    marked.add(notificationId);
    final index = notifications.indexWhere((item) => item.id == notificationId);
    if (index >= 0) {
      notifications[index] = notifications[index].copyWith(isRead: true);
    }
  }

  @override
  Future<void> notifyUser({
    required String userId,
    required String title,
    required String message,
  }) => throw UnimplementedError();
}
