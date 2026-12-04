// HU-02 | Verificación del correo por token
// Épica 1: AUTENTICACIÓN
// Prioridad: Alta | Puntos: 3 | Horas: 15 | Trazabilidad: RF-02, RN-01
// Como alumno registrado, quiero recibir un enlace de verificación en mi correo institucional, para confirmar que el correo me pertenece y activar mi cuenta.
//
// Tareas de la historia:
//  - Backend | Generación y expiración del token de verificación | 3
//  - Backend | Envío del correo de verificación | 4
//  - Backend | Endpoints de verificación y reenvío | 3
//  - Frontend | Pantallas de confirmación, error y reenvío | 3
//  - Pruebas | Pruebas de token vencido y ya usado | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-02 Verificación del correo por token', () {
    test('CA-01: Dado un registro nuevo, cuando se crea la cuenta, entonces se envía un token de verificación al correo.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Dado un token válido y vigente, cuando lo abro, entonces la cuenta pasa a estado verificado con rol Usuario Base.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Dado un token vencido o ya usado, cuando lo abro, entonces se me ofrece reenviar uno nuevo.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
