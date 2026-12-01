import '../../../core/storage/token_storage.dart';
import '../domain/account.dart';
import '../domain/auth_exception.dart';
import '../domain/auth_repository.dart';
import '../domain/user.dart';
import '../domain/user_permissions.dart';

/// Registro interno de una cuenta en el mock (incluye datos que el dominio
/// no expone, como la contraseña y el token de verificación pendiente).
class _Account {
  _Account({required this.user, required this.password, this.pendingToken});

  User user;
  String password;
  String? pendingToken;
  String? resetToken;
  DateTime? resetExpiresAt;
  bool deleted = false;
  bool hasActiveRentals = false;
  bool hasOpenIncidences = false;
  final List<ActiveSession> sessions = [];
  final List<AppNotification> notifications = [];
}

/// Implementación en memoria de [AuthRepository] para trabajar sin backend.
///
/// Simula registro, verificación por token, login/logout y edición de
/// perfil. El "JWT" es un token ficticio que se guarda en [TokenStorage],
/// igual que haría la implementación real, de modo que el resto de la app
/// no note la diferencia cuando se conecte la API.
class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this._tokenStorage, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now {
    // Cuenta de demostración ya verificada, para entrar directo en pruebas.
    // Credenciales: demo@utez.edu.mx / demo1234
    const demo = User(
      id: 'u-demo',
      email: 'demo@utez.edu.mx',
      fullName: 'Usuario Demo',
      phone: '7771234567',
      status: AccountStatus.verified,
      permissions: UserPermissions(
        renter: true,
        seller: true,
        reception: true,
        admin: true,
      ),
      badges: <String>['Miembro UTEZ', 'Vendedor activo'],
    );
    final demoAccount = _Account(user: demo, password: 'demo1234');
    demoAccount.notifications.addAll([
      AppNotification(
        id: 'n-0',
        type: NotificationType.rental,
        rentalId: 'r-2',
        title: 'Solicitud pendiente',
        message:
            'Tu solicitud de "Bata de laboratorio" está pendiente de '
            'aprobación. Te avisaremos cuando cambie de estado.',
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
      AppNotification(
        id: 'n-1',
        type: NotificationType.account,
        title: 'Bienvenido a SRUU',
        message: 'Tu cuenta está verificada y lista para usar.',
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
        isRead: true,
      ),
    ]);
    _notificationCounter = 2;
    _accounts[demo.email] = demoAccount;

    // Cuentas de ejemplo para el panel de administración (HU-24/25).
    const laura = User(
      id: 'u-laura',
      email: 'laura@utez.edu.mx',
      fullName: 'Laura M.',
      status: AccountStatus.verified,
      permissions: UserPermissions(renter: true, seller: true),
    );
    const pedro = User(
      id: 'u-pedro',
      email: 'pedro@utez.edu.mx',
      fullName: 'Pedro S.',
      status: AccountStatus.verified,
      permissions: UserPermissions(seller: true),
    );
    _accounts[laura.email] = _Account(user: laura, password: 'laura1234');
    _accounts[pedro.email] = _Account(user: pedro, password: 'pedro1234');
  }

  static const _domain = '@utez.edu.mx';

  /// Vigencia del token de recuperación de contraseña (HU-28).
  static const resetTokenTtl = Duration(minutes: 15);
  static const _networkDelay = Duration(milliseconds: 400);

  final TokenStorage _tokenStorage;

  /// Reloj del mock; las pruebas lo sustituyen para simular vencimientos.
  final DateTime Function() _now;
  final Map<String, _Account> _accounts = {};

  /// Correo del usuario con sesión activa en el mock (espejo del token).
  String? _sessionEmail;
  String? _sessionId;
  int _idCounter = 0;
  int _sessionCounter = 0;
  int _notificationCounter = 0;

  bool _isInstitutional(String email) => email.toLowerCase().endsWith(_domain);

  String _normalize(String email) => email.trim().toLowerCase();

  @override
  Future<RegistrationResult> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(_networkDelay);
    final normalized = _normalize(email);

    if (!_isInstitutional(normalized)) {
      throw const InvalidInstitutionalEmail();
    }
    if (_accounts.containsKey(normalized)) {
      throw const EmailAlreadyRegistered();
    }

    final token = _generateToken();
    final user = User(
      id: 'u-${_idCounter++}',
      email: normalized,
      fullName: fullName.trim(),
    );
    _accounts[normalized] = _Account(
      user: user,
      password: password,
      pendingToken: token,
    );

    return RegistrationResult(user: user, devToken: token);
  }

  @override
  Future<User> verifyEmail({
    required String email,
    required String token,
  }) async {
    await Future<void>.delayed(_networkDelay);
    final account = _accounts[_normalize(email)];

    if (account == null ||
        account.pendingToken == null ||
        account.pendingToken != token.trim()) {
      throw const InvalidVerificationToken();
    }

    account.user = account.user.copyWith(status: AccountStatus.verified);
    account.pendingToken = null;
    return account.user;
  }

  @override
  Future<String> resendVerificationToken({required String email}) async {
    await Future<void>.delayed(_networkDelay);
    final account = _accounts[_normalize(email)];

    if (account == null) {
      throw const InvalidCredentials();
    }
    if (account.user.isVerified) {
      throw const AccountNotVerified();
    }

    final token = _generateToken();
    account.pendingToken = token;
    return token;
  }

  @override
  Future<User> login({required String email, required String password}) async {
    await Future<void>.delayed(_networkDelay);
    final account = _accounts[_normalize(email)];

    if (account == null || account.password != password) {
      throw const InvalidCredentials();
    }
    if (!account.user.isVerified) {
      throw const AccountNotVerified();
    }
    if (account.deleted) throw const AccountDeleted();

    final now = DateTime.now();
    final session = ActiveSession(
      id: 's-${_sessionCounter++}',
      device: 'Dispositivo actual',
      createdAt: now,
      lastAccessAt: now,
      isCurrent: true,
    );
    account.sessions.add(session);
    await _tokenStorage.saveAccessToken(_fakeJwtFor(account.user));
    _sessionEmail = account.user.email;
    _sessionId = session.id;
    return account.user;
  }

  @override
  Future<void> logout() async {
    await Future<void>.delayed(_networkDelay);
    final account = _currentAccount();
    if (account != null && _sessionId != null) {
      account.sessions.removeWhere((s) => s.id == _sessionId);
    }
    await _tokenStorage.clear();
    _sessionEmail = null;
    _sessionId = null;
  }

  @override
  Future<User?> currentUser() async {
    final token = await _tokenStorage.readAccessToken();
    if (token == null) {
      _sessionEmail = null;
      return null;
    }
    final account = _currentAccount();
    if (account == null) {
      _sessionEmail = null;
      _sessionId = null;
      return null;
    }
    return account.user;
  }

  @override
  Future<User> updateProfile({String? fullName, String? phone}) async {
    await Future<void>.delayed(_networkDelay);
    final account = _currentAccount();

    if (account == null) {
      throw const InvalidCredentials();
    }

    account.user = account.user.copyWith(
      fullName: fullName?.trim(),
      phone: phone?.trim(),
    );
    return account.user;
  }

  @override
  Future<List<User>> listUsers() async {
    await Future<void>.delayed(_networkDelay);
    return _accounts.values.map((a) => a.user).toList()
      ..sort((a, b) => a.fullName.compareTo(b.fullName));
  }

  @override
  Future<User> setPermission({
    required String userId,
    required ManagedPermission permission,
    required bool active,
    String? reason,
  }) async {
    await Future<void>.delayed(_networkDelay);
    final account = _accounts.values.firstWhere(
      (a) => a.user.id == userId,
      orElse: () => throw const InvalidCredentials(),
    );
    // Cambia solo el permiso indicado, sin tocar el otro (RN-02).
    final current = account.user.permissions;
    final updated = switch (permission) {
      ManagedPermission.renter => current.copyWith(renter: active),
      ManagedPermission.seller => current.copyWith(seller: active),
    };
    account.user = account.user.copyWith(permissions: updated);
    return account.user;
  }

  // --- Seguridad y ciclo de vida de la cuenta (HU-28 a HU-31) ------------

  @override
  Future<String> requestPasswordReset({required String email}) async {
    await Future<void>.delayed(_networkDelay);
    final account = _accounts[_normalize(email)];
    if (account == null || account.deleted) return '';
    final token = _generateToken();
    account.resetToken = token;
    account.resetExpiresAt = _now().add(resetTokenTtl);
    return token;
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    await Future<void>.delayed(_networkDelay);
    final account = _accounts[_normalize(email)];
    if (account == null ||
        account.deleted ||
        account.resetToken == null ||
        account.resetToken != token.trim() ||
        account.resetExpiresAt == null ||
        _now().isAfter(account.resetExpiresAt!)) {
      throw const InvalidResetToken();
    }
    _requireStrongPassword(newPassword);
    account.password = newPassword;
    account.resetToken = null;
    account.resetExpiresAt = null;
    account.sessions.clear();
    await _tokenStorage.clear();
    _sessionEmail = null;
    _sessionId = null;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await Future<void>.delayed(_networkDelay);
    final account = _currentAccount();
    if (account == null) throw const InvalidCredentials();
    if (account.password != currentPassword) throw const IncorrectPassword();
    _requireStrongPassword(newPassword);
    account.password = newPassword;
    account.notifications.add(
      AppNotification(
        id: 'n-${_notificationCounter++}',
        title: 'Contraseña actualizada',
        message: 'Tu contraseña fue cambiada correctamente.',
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<List<ActiveSession>> listSessions() async {
    await Future<void>.delayed(_networkDelay);
    final account = _currentAccount();
    if (account == null) throw const InvalidCredentials();
    return account.sessions
        .map((s) => s.copyWith(isCurrent: s.id == _sessionId))
        .toList()
      ..sort((a, b) => b.lastAccessAt.compareTo(a.lastAccessAt));
  }

  @override
  Future<void> revokeSession({required String sessionId}) async {
    await Future<void>.delayed(_networkDelay);
    final account = _currentAccount();
    if (account == null) throw const InvalidCredentials();
    account.sessions.removeWhere((s) => s.id == sessionId);
    if (sessionId == _sessionId) {
      await _tokenStorage.clear();
      _sessionEmail = null;
      _sessionId = null;
    }
  }

  @override
  Future<void> deleteAccount({required String password}) async {
    await Future<void>.delayed(_networkDelay);
    final account = _currentAccount();
    if (account == null) throw const InvalidCredentials();
    if (account.password != password) throw const IncorrectPassword();
    if (account.hasActiveRentals || account.hasOpenIncidences) {
      throw const AccountDeletionBlocked();
    }
    account
      ..deleted = true
      ..user = account.user.copyWith(fullName: 'Usuario eliminado')
      ..sessions.clear()
      ..notifications.clear();
    await _tokenStorage.clear();
    _sessionEmail = null;
    _sessionId = null;
  }

  @override
  Future<List<AppNotification>> listNotifications() async {
    await Future<void>.delayed(_networkDelay);
    final account = _currentAccount();
    if (account == null) throw const InvalidCredentials();
    return List<AppNotification>.from(account.notifications)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<void> markNotificationRead({required String notificationId}) async {
    await Future<void>.delayed(_networkDelay);
    final account = _currentAccount();
    if (account == null) throw const InvalidCredentials();
    final index = account.notifications.indexWhere(
      (n) => n.id == notificationId,
    );
    if (index >= 0) {
      account.notifications[index] = account.notifications[index].copyWith(
        isRead: true,
      );
    }
  }

  @override
  Future<void> notifyUser({
    required String userId,
    required String title,
    required String message,
    NotificationType type = NotificationType.system,
    String? rentalId,
  }) async {
    await Future<void>.delayed(_networkDelay);
    final account = _accounts.values.firstWhere(
      (a) => a.user.id == userId,
      orElse: () => throw const InvalidCredentials(),
    );
    account.notifications.add(
      AppNotification(
        id: 'n-${_notificationCounter++}',
        type: type,
        rentalId: rentalId,
        title: title,
        message: message,
        createdAt: DateTime.now(),
      ),
    );
  }

  /// Permite simular rentas/incidencias que bloquean la baja (HU-31).
  void setDeletionBlockers(
    String email, {
    bool rentals = false,
    bool incidences = false,
  }) {
    final account = _accounts[_normalize(email)];
    if (account == null) return;
    account.hasActiveRentals = rentals;
    account.hasOpenIncidences = incidences;
  }

  _Account? _currentAccount() {
    final email = _sessionEmail;
    if (email == null || _sessionId == null) return null;
    final account = _accounts[email];
    if (account == null || account.deleted) return null;
    if (!account.sessions.any((s) => s.id == _sessionId)) {
      _sessionEmail = null;
      _sessionId = null;
      return null;
    }
    return account;
  }

  void _requireStrongPassword(String password) {
    if (password.length < 8 || password.length > 72) {
      throw const InvalidAuthData(
        'La contraseña debe tener entre 8 y 72 caracteres',
      );
    }
  }

  String _generateToken() =>
      (100000 + DateTime.now().microsecondsSinceEpoch % 900000).toString();

  String _fakeJwtFor(User user) =>
      'mock.${user.id}.${DateTime.now().millisecondsSinceEpoch}';
}
