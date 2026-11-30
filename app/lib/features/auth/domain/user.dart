import 'user_permissions.dart';

/// Estado de la cuenta según el ciclo de vida del DFR (HU-01, HU-02).
///
/// Un registro nuevo nace [pendingVerification] y pasa a [verified] cuando
/// el usuario confirma su correo con el token (RN-01).
enum AccountStatus {
  /// Cuenta creada pero correo aún no verificado.
  pendingVerification,

  /// Correo verificado: ya es Usuario Base y puede iniciar sesión.
  verified,
}

enum VouchStatus {
  none('Sin aval'),
  pending('Aval en proceso'),
  endorsed('Avalado');

  const VouchStatus(this.label);

  final String label;
}

/// Usuario de la comunidad UTEZ (Usuario Base) con sus permisos de cuenta.
///
/// El dominio no conoce JSON ni HTTP: es un modelo puro. La traducción
/// desde/hacia la API vive en la capa `data`.
class User {
  const User({
    required this.id,
    required this.email,
    required this.fullName,
    this.phone,
    this.status = AccountStatus.pendingVerification,
    this.permissions = const UserPermissions(),
    this.vouchStatus = VouchStatus.none,
    this.badges = const <String>[],
  });

  final String id;

  /// Correo institucional @utez.edu.mx. No es editable (HU-04).
  final String email;

  final String fullName;

  /// Dato de contacto editable por el usuario (HU-04).
  final String? phone;

  final AccountStatus status;

  final UserPermissions permissions;

  final VouchStatus vouchStatus;

  final List<String> badges;

  bool get isVerified => status == AccountStatus.verified;

  bool get isEndorsed => vouchStatus == VouchStatus.endorsed;

  User copyWith({
    String? fullName,
    String? phone,
    AccountStatus? status,
    UserPermissions? permissions,
    VouchStatus? vouchStatus,
    List<String>? badges,
  }) {
    return User(
      id: id,
      email: email,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      status: status ?? this.status,
      permissions: permissions ?? this.permissions,
      vouchStatus: vouchStatus ?? this.vouchStatus,
      badges: badges ?? this.badges,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is User &&
      other.id == id &&
      other.email == email &&
      other.fullName == fullName &&
      other.phone == phone &&
      other.status == status &&
      other.permissions == permissions &&
      other.vouchStatus == vouchStatus &&
      _sameBadges(other.badges);

  @override
  int get hashCode => Object.hash(
    id,
    email,
    fullName,
    phone,
    status,
    permissions,
    vouchStatus,
    Object.hashAll(badges),
  );

  @override
  String toString() =>
      'User(id: $id, email: $email, status: $status, '
      'permissions: $permissions, vouchStatus: $vouchStatus)';

  bool _sameBadges(List<String> other) =>
      badges.length == other.length &&
      badges.every((badge) => other.contains(badge));
}
