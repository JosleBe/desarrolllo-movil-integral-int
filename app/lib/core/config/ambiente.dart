import 'package:flutter/material.dart';

abstract final class Ambiente {
  static const String nombre = String.fromEnvironment(
    'AMBIENTE',
    defaultValue: 'dev',
  );

  static const PerfilAmbiente dev = PerfilAmbiente(
    nombre: 'dev',
    apiBase: 'http://10.0.2.2:8080/api',
    logsVerbosos: true,
    mostrarBanner: true,
    color: Colors.teal,
  );

  static const PerfilAmbiente qa = PerfilAmbiente(
    nombre: 'qa',
    apiBase: 'https://qa.dominio.edu.mx/api',
    logsVerbosos: true,
    mostrarBanner: true,
    color: Colors.orange,
  );

  static const PerfilAmbiente prod = PerfilAmbiente(
    nombre: 'prod',
    apiBase: 'https://api.dominio.edu.mx',
    logsVerbosos: false,
    mostrarBanner: false,
    color: Colors.indigo,
  );

  static const Map<String, PerfilAmbiente> perfiles = <String, PerfilAmbiente>{
    'dev': dev,
    'qa': qa,
    'prod': prod,
  };

  static const PerfilAmbiente actual = nombre == 'qa'
      ? qa
      : nombre == 'prod'
      ? prod
      : dev;

  static const String apiBase = nombre == 'qa'
      ? 'https://qa.dominio.edu.mx/api'
      : nombre == 'prod'
      ? 'https://api.dominio.edu.mx'
      : 'http://10.0.2.2:8080/api';
  static const bool logsVerbosos = nombre != 'prod';
  static const bool mostrarBanner = nombre != 'prod';
  static const Color color = nombre == 'qa'
      ? Colors.orange
      : nombre == 'prod'
      ? Colors.indigo
      : Colors.teal;

  static bool get isDev => nombre == 'dev';
  static bool get isQa => nombre == 'qa';
  static bool get isProd => nombre == 'prod';

  static bool esValido(String value) => perfiles.containsKey(value);
}

class PerfilAmbiente {
  const PerfilAmbiente({
    required this.nombre,
    required this.apiBase,
    required this.logsVerbosos,
    required this.mostrarBanner,
    required this.color,
  });

  final String nombre;
  final String apiBase;
  final bool logsVerbosos;
  final bool mostrarBanner;
  final Color color;
}
