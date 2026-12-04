import 'ambiente.dart';

abstract final class Env {
  static const String name = Ambiente.nombre;

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: Ambiente.apiBase,
  );

  static const bool _useApiFlag = bool.fromEnvironment('USE_API');

  static bool get isDev => Ambiente.isDev;
  static bool get isQa => Ambiente.isQa;
  static bool get isProd => Ambiente.isProd;
  static bool get useApi => _useApiFlag || isQa || isProd;
}
