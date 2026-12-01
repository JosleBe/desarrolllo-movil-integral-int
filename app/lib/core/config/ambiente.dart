import 'package:flutter/material.dart';

abstract final class Ambiente {
  static const String nombre = String.fromEnvironment(
    'AMBIENTE',
    defaultValue: 'dev',
  );

  static const String _urlDev = 'http://10.0.2.2:8085/api';
  static const String _urlQa = 'https://qa.dominio.edu.mx/api';
  static const String _urlProd = 'http://44.206.131.55:8085/api';

  static const PerfilAmbiente dev = PerfilAmbiente(
    nombre: 'dev',
    apiBase: _urlDev,
    logsVerbosos: true,
    mostrarBanner: true,
    color: Colors.teal,
  );

  static const PerfilAmbiente qa = PerfilAmbiente(
    nombre: 'qa',
    apiBase: _urlQa,
    logsVerbosos: true,
    mostrarBanner: true,
    color: Colors.orange,
  );

  static const PerfilAmbiente prod = PerfilAmbiente(
    nombre: 'prod',
    apiBase: _urlProd,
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

  // Única fuente de verdad: la URL sale del perfil activo.
  static const String apiBase = nombre == 'qa'
      ? _urlQa
      : nombre == 'prod'
      ? _urlProd
      : _urlDev;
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
