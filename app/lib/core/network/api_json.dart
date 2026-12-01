import 'package:dio/dio.dart';

/// Lectura tolerante del JSON del backend, compartida por los repositorios
/// de API (los montos llegan como número y las fechas en ISO-8601 UTC).
abstract final class ApiJson {
  static String text(Object? value, [String fallback = '']) =>
      value?.toString() ?? fallback;

  static String? textOrNull(Object? value) {
    final text = value?.toString();
    return text == null || text.isEmpty ? null : text;
  }

  static double number(Object? value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

  static int integer(Object? value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? 0;

  static DateTime? date(Object? value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toLocal();
  }

  static List<Map<String, dynamic>> list(Object? value) =>
      (value as List<dynamic>? ?? const [])
          .map((item) => item as Map<String, dynamic>)
          .toList();

  /// Fecha en ISO-8601 UTC para enviar al servidor.
  static String iso(DateTime value) => value.toUtc().toIso8601String();

  /// Código estable del error (`{"code": "...", "message": "..."}`).
  static String? errorCode(DioException error) {
    final data = error.response?.data;
    return data is Map<String, dynamic> ? data['code'] as String? : null;
  }

  static String? errorMessage(DioException error) {
    final data = error.response?.data;
    return data is Map<String, dynamic> ? data['message'] as String? : null;
  }

  static bool isNetwork(DioException error) => switch (error.type) {
    DioExceptionType.connectionError ||
    DioExceptionType.connectionTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.sendTimeout => true,
    _ => false,
  };

  static const networkMessage =
      'No pudimos conectar con el servidor. Revisa tu conexión e intenta de nuevo.';
}
