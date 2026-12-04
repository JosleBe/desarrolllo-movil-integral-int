// HU-28 | Recuperar contraseña
// Épica 6: CUENTA Y SEGURIDAD
// Prioridad: Alta | Puntos: 3 | Horas: 12 | Trazabilidad: Complementa HU-02, HU-03; RNF-02
// Como usuario, quiero restablecer mi contraseña mediante un enlace o token enviado a mi correo institucional, para recuperar el acceso si la olvido.
//
// Tareas de la historia:
//  - Backend | Endpoint de solicitud y validación de token de recuperación | 4
//  - Backend | Envío de correo con enlace/token | 2
//  - Frontend | Pantallas 'Olvidé mi contraseña' y 'Nueva contraseña' | 4
//  - Pruebas | Pruebas de expiración y un solo uso del token | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-28 Recuperar contraseña', () {
    test('CA-01: Puedo solicitar el restablecimiento ingresando mi correo institucional.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Recibo un enlace o token que expira (ej. 15 min) y es de un solo uso.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: El sistema muestra un mensaje genérico aunque el correo no exista.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
