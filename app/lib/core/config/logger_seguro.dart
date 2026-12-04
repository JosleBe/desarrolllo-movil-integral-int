import 'package:flutter/foundation.dart';

import 'ambiente.dart';

abstract final class LoggerSeguro {
  static final RegExp _bearer = RegExp(
    r'Bearer\s+[A-Za-z0-9._~-]+',
    caseSensitive: false,
  );
  static final RegExp _jwt = RegExp(
    r'\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\b',
  );
  static final RegExp _correo = RegExp(r'[\w.+-]+@[\w-]+\.[\w.-]+');
  static final RegExp _campoSensible = RegExp(
    r'''\b(token|accessToken|refreshToken|password|clave|contraseña|secret|authorization|bearer)\b\s*[:=]\s*("[^"]*"|'[^']*'|[^\s,;}]+)''',
    caseSensitive: false,
  );

  static bool get habilitado =>
      Ambiente.logsVerbosos && !kReleaseMode && !Ambiente.isProd;

  static void debug(
    Object? mensaje, {
    String tag = 'DEBUG',
    Object? error,
    StackTrace? stackTrace,
    bool sensible = false,
  }) {
    _emitir('DEBUG', tag, mensaje, error, stackTrace, sensible);
  }

  static void info(
    Object? mensaje, {
    String tag = 'INFO',
    Object? error,
    StackTrace? stackTrace,
    bool sensible = false,
  }) {
    _emitir('INFO', tag, mensaje, error, stackTrace, sensible);
  }

  static void error(
    Object? mensaje, {
    String tag = 'ERROR',
    Object? error,
    StackTrace? stackTrace,
    bool sensible = false,
  }) {
    _emitir('ERROR', tag, mensaje, error, stackTrace, sensible);
  }

  static String redactar(Object? valor) {
    if (valor == null) return '';
    if (valor is StackTrace) return _simplificarStack(valor);

    final texto = valor.toString();
    if (texto.isEmpty) return '';

    return texto
        .replaceAllMapped(_bearer, (_) => 'Bearer [TOKEN]')
        .replaceAllMapped(_jwt, (_) => '[TOKEN]')
        .replaceAllMapped(_correo, (_) => '[EMAIL]')
        .replaceAllMapped(_campoSensible, (match) {
          final clave = match.group(1);
          return '$clave=[REDACTED]';
        });
  }

  static void _emitir(
    String nivel,
    String tag,
    Object? mensaje,
    Object? error,
    StackTrace? stackTrace,
    bool sensible,
  ) {
    if (!habilitado) return;
    if (sensible) {
      debugPrint('[$tag][$nivel] [REDACTED]');
      return;
    }

    final buffer = StringBuffer('[$tag][$nivel] ${redactar(mensaje)}');
    if (error != null) buffer.write(' error=${redactar(error)}');
    if (stackTrace != null) buffer.write(' stack=${redactar(stackTrace)}');
    debugPrint(buffer.toString());
  }

  static String _simplificarStack(StackTrace stackTrace) {
    final texto = stackTrace.toString();
    if (!kReleaseMode) return redactar(texto);

    return texto
        .split('\n')
        .where((linea) => linea.trim().isNotEmpty)
        .take(3)
        .map((linea) => redactar(linea).trim())
        .join(' | ');
  }
}
