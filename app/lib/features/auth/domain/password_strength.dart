/// Reglas de contraseña compartidas con el backend (`PasswordPolicy`):
/// de 8 a 72 caracteres (72 es el máximo que BCrypt toma en cuenta).
abstract final class PasswordRules {
  static const minLength = 8;
  static const maxLength = 72;

  /// Mensaje de error si [password] no cumple las reglas, o `null`.
  static String? validate(String? password) {
    final value = password ?? '';
    if (value.length < minLength) return 'Mínimo $minLength caracteres';
    if (value.length > maxLength) return 'Máximo $maxLength caracteres';
    return null;
  }
}

/// Fuerza estimada de una contraseña para el indicador visual (HU-29).
enum PasswordStrength {
  invalid('Muy corta', 0),
  weak('Débil', 0.34),
  medium('Media', 0.67),
  strong('Fuerte', 1);

  const PasswordStrength(this.label, this.progress);

  final String label;

  /// Avance de la barra del indicador, de 0 a 1.
  final double progress;

  /// Evalúa la contraseña: longitud válida más variedad de caracteres
  /// (minúsculas, mayúsculas, números y símbolos).
  static PasswordStrength of(String password) {
    if (PasswordRules.validate(password) != null) return invalid;
    var variety = 0;
    if (RegExp('[a-z]').hasMatch(password)) variety++;
    if (RegExp('[A-Z]').hasMatch(password)) variety++;
    if (RegExp('[0-9]').hasMatch(password)) variety++;
    if (RegExp('[^A-Za-z0-9]').hasMatch(password)) variety++;
    final score = variety + (password.length >= 12 ? 1 : 0);
    if (score >= 4) return strong;
    if (score >= 2) return medium;
    return weak;
  }
}
