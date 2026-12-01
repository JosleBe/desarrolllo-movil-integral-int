import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/core/storage/token_storage.dart';
import 'package:sruu/features/auth/data/mock_auth_repository.dart';
import 'package:sruu/features/auth/domain/auth_exception.dart';
import 'package:sruu/features/auth/domain/user.dart';

void main() {
  late MockAuthRepository repository;
  late TokenStorage tokenStorage;

  setUp(() {
    // Respalda flutter_secure_storage con un mapa en memoria para las pruebas.
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    tokenStorage = TokenStorage(const FlutterSecureStorage());
    repository = MockAuthRepository(tokenStorage);
  });

  group('registro (HU-01, RN-01)', () {
    test('rechaza correo que no es @utez.edu.mx', () {
      expect(
        () => repository.register(
          fullName: 'Ana',
          email: 'ana@gmail.com',
          password: 'password1',
        ),
        throwsA(isA<InvalidInstitutionalEmail>()),
      );
    });

    test('crea cuenta pendiente de verificación con correo válido', () async {
      final result = await repository.register(
        fullName: 'Ana',
        email: 'ana@utez.edu.mx',
        password: 'password1',
      );

      expect(result.user.email, 'ana@utez.edu.mx');
      expect(result.user.status, AccountStatus.pendingVerification);
      expect(result.devToken, isNotEmpty);
    });

    test('rechaza correo ya registrado', () async {
      await repository.register(
        fullName: 'Ana',
        email: 'ana@utez.edu.mx',
        password: 'password1',
      );

      expect(
        () => repository.register(
          fullName: 'Ana 2',
          email: 'ana@utez.edu.mx',
          password: 'password2',
        ),
        throwsA(isA<EmailAlreadyRegistered>()),
      );
    });
  });

  group('verificación por token (HU-02)', () {
    test('token válido deja la cuenta verificada', () async {
      final reg = await repository.register(
        fullName: 'Ana',
        email: 'ana@utez.edu.mx',
        password: 'password1',
      );

      final user = await repository.verifyEmail(
        email: 'ana@utez.edu.mx',
        token: reg.devToken,
      );

      expect(user.status, AccountStatus.verified);
    });

    test('token inválido lanza InvalidVerificationToken', () async {
      await repository.register(
        fullName: 'Ana',
        email: 'ana@utez.edu.mx',
        password: 'password1',
      );

      expect(
        () => repository.verifyEmail(
          email: 'ana@utez.edu.mx',
          token: '000000',
        ),
        throwsA(isA<InvalidVerificationToken>()),
      );
    });

    test('token ya usado deja de ser válido', () async {
      final reg = await repository.register(
        fullName: 'Ana',
        email: 'ana@utez.edu.mx',
        password: 'password1',
      );
      await repository.verifyEmail(
        email: 'ana@utez.edu.mx',
        token: reg.devToken,
      );

      expect(
        () => repository.verifyEmail(
          email: 'ana@utez.edu.mx',
          token: reg.devToken,
        ),
        throwsA(isA<InvalidVerificationToken>()),
      );
    });
  });

  group('login y logout (HU-03)', () {
    test('no permite login si la cuenta no está verificada', () async {
      await repository.register(
        fullName: 'Ana',
        email: 'ana@utez.edu.mx',
        password: 'password1',
      );

      expect(
        () => repository.login(
          email: 'ana@utez.edu.mx',
          password: 'password1',
        ),
        throwsA(isA<AccountNotVerified>()),
      );
    });

    test('login con credenciales incorrectas lanza InvalidCredentials', () {
      expect(
        () => repository.login(
          email: 'demo@utez.edu.mx',
          password: 'malapass',
        ),
        throwsA(isA<InvalidCredentials>()),
      );
    });

    test('login exitoso guarda el token y expone el usuario', () async {
      final user = await repository.login(
        email: 'demo@utez.edu.mx',
        password: 'demo1234',
      );

      expect(user.email, 'demo@utez.edu.mx');
      expect(await tokenStorage.readAccessToken(), isNotNull);
      expect(await repository.currentUser(), isNotNull);
    });

    test('logout limpia el token y la sesión', () async {
      await repository.login(
        email: 'demo@utez.edu.mx',
        password: 'demo1234',
      );
      await repository.logout();

      expect(await tokenStorage.readAccessToken(), isNull);
      expect(await repository.currentUser(), isNull);
    });
  });

  group('perfil (HU-04)', () {
    test('actualiza nombre y teléfono sin cambiar el correo', () async {
      await repository.login(
        email: 'demo@utez.edu.mx',
        password: 'demo1234',
      );

      final updated = await repository.updateProfile(
        fullName: 'Nombre Nuevo',
        phone: '7779998888',
      );

      expect(updated.fullName, 'Nombre Nuevo');
      expect(updated.phone, '7779998888');
      expect(updated.email, 'demo@utez.edu.mx');
    });
  });

  group('recuperar contraseña (HU-28)', () {
    test('el token de recuperación es de un solo uso', () async {
      final token = await repository.requestPasswordReset(
        email: 'demo@utez.edu.mx',
      );
      expect(token, isNotEmpty);

      await repository.resetPassword(
        email: 'demo@utez.edu.mx',
        token: token,
        newPassword: 'nueva12345',
      );

      expect(
        () => repository.resetPassword(
          email: 'demo@utez.edu.mx',
          token: token,
          newPassword: 'otra123456',
        ),
        throwsA(isA<InvalidResetToken>()),
      );

      final user = await repository.login(
        email: 'demo@utez.edu.mx',
        password: 'nueva12345',
      );
      expect(user.email, 'demo@utez.edu.mx');
    });

    test('correo desconocido no revela información', () async {
      final token = await repository.requestPasswordReset(
        email: 'nadie@utez.edu.mx',
      );
      expect(token, isEmpty);
    });
  });

  group('cambiar contraseña (HU-29)', () {
    test('valida la contraseña actual y la fuerza de la nueva', () async {
      await repository.login(
        email: 'demo@utez.edu.mx',
        password: 'demo1234',
      );

      expect(
        () => repository.changePassword(
          currentPassword: 'incorrecta',
          newPassword: 'nueva12345',
        ),
        throwsA(isA<IncorrectPassword>()),
      );

      expect(
        () => repository.changePassword(
          currentPassword: 'demo1234',
          newPassword: 'corta',
        ),
        throwsA(isA<InvalidAuthData>()),
      );

      await repository.changePassword(
        currentPassword: 'demo1234',
        newPassword: 'nueva12345',
      );

      final notifications = await repository.listNotifications();
      expect(
        notifications.map((n) => n.title),
        contains('Contraseña actualizada'),
      );
    });
  });

  group('sesiones activas (HU-30)', () {
    test('lista dispositivos y cierra sesiones remotas', () async {
      await repository.login(
        email: 'demo@utez.edu.mx',
        password: 'demo1234',
      );
      await repository.login(
        email: 'demo@utez.edu.mx',
        password: 'demo1234',
      );

      var sessions = await repository.listSessions();
      expect(sessions, hasLength(2));
      expect(sessions.where((s) => s.isCurrent), hasLength(1));

      final other = sessions.firstWhere((s) => !s.isCurrent);
      await repository.revokeSession(sessionId: other.id);
      sessions = await repository.listSessions();
      expect(sessions, hasLength(1));
      expect(sessions.single.isCurrent, isTrue);
    });

    test('cerrar la sesión actual invalida el token', () async {
      await repository.login(
        email: 'demo@utez.edu.mx',
        password: 'demo1234',
      );
      final current = (await repository.listSessions()).single;

      await repository.revokeSession(sessionId: current.id);

      expect(await repository.currentUser(), isNull);
      expect(await tokenStorage.readAccessToken(), isNull);
    });
  });

  group('baja de cuenta (HU-31)', () {
    test('bloquea la baja con rentas o incidencias abiertas', () async {
      await repository.login(
        email: 'demo@utez.edu.mx',
        password: 'demo1234',
      );
      repository.setDeletionBlockers(
        'demo@utez.edu.mx',
        rentals: true,
      );

      expect(
        () => repository.deleteAccount(password: 'demo1234'),
        throwsA(isA<AccountDeletionBlocked>()),
      );

      expect(await repository.currentUser(), isNotNull);
    });

    test('confirma con contraseña y deja la sesión cerrada', () async {
      await repository.login(
        email: 'demo@utez.edu.mx',
        password: 'demo1234',
      );

      expect(
        () => repository.deleteAccount(password: 'incorrecta'),
        throwsA(isA<IncorrectPassword>()),
      );

      await repository.deleteAccount(password: 'demo1234');

      expect(await repository.currentUser(), isNull);
      expect(
        () => repository.login(
          email: 'demo@utez.edu.mx',
          password: 'demo1234',
        ),
        throwsA(isA<AccountDeleted>()),
      );
    });
  });

  group('avisos de la cuenta (HU-27)', () {
    test('notifica al usuario y permite marcar como leído', () async {
      final user = await repository.login(
        email: 'demo@utez.edu.mx',
        password: 'demo1234',
      );

      await repository.notifyUser(
        userId: user.id,
        title: 'Publicación pausada',
        message: 'Motivo: revisión de administrador',
      );

      var notifications = await repository.listNotifications();
      final created = notifications.firstWhere(
        (n) => n.title == 'Publicación pausada',
      );
      expect(created.isRead, isFalse);
      expect(created.message, contains('revisión de administrador'));

      await repository.markNotificationRead(notificationId: created.id);
      notifications = await repository.listNotifications();
      expect(
        notifications.firstWhere((n) => n.id == created.id).isRead,
        isTrue,
      );
    });
  });
}
