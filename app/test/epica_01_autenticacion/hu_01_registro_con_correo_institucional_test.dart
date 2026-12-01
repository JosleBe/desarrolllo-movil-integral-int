// HU-01 | Registro con correo institucional
// Épica 1: AUTENTICACIÓN
// Prioridad: Alta | Puntos: 5 | Horas: 16 | Trazabilidad: RF-01, RN-01, RNF-01
// Como alumno o personal de la UTEZ, quiero registrarme con mi correo @utez.edu.mx, para acceder a la plataforma como parte de la comunidad universitaria.
//
// Tareas de la historia:
//  - Base de datos | Modelo de usuarios (correo único, estado de cuenta) | 3
//  - Backend | Endpoint de registro con validación del dominio @utez.edu.mx | 4
//  - Backend | Hash de contraseña con BCrypt/Argon2 | 2
//  - Frontend | Formulario de registro con validaciones | 4
//  - Pruebas | Pruebas de dominio válido e inválido | 3

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-01 Registro con correo institucional', () {
    test('CA-01: Dado un correo con dominio distinto a @utez.edu.mx, cuando intento registrarme, entonces el sistema rechaza el registro y muestra un mensaje claro.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Dado un correo institucional válido, cuando completo el formulario, entonces se crea la cuenta en estado pendiente de verificación.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: La contraseña se almacena con hash seguro (BCrypt o Argon2).', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
