// HU-29 | Cambiar contraseña desde el perfil
// Épica 6: CUENTA Y SEGURIDAD
// Prioridad: Media | Puntos: 2 | Horas: 7 | Trazabilidad: Complementa HU-03, HU-04; RNF-02
// Como usuario, quiero cambiar mi contraseña ingresando la actual, para mantener mi cuenta segura.
//
// Tareas de la historia:
//  - Backend | Endpoint de cambio de contraseña con validación | 2
//  - Backend | Correo de notificación de cambio | 1
//  - Frontend | Formulario de cambio con indicador de fuerza | 3
//  - Pruebas | Pruebas de validación y notificación | 1

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-29 Cambiar contraseña desde el perfil', () {
    test('CA-01: Debo ingresar mi contraseña actual para poder cambiarla.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: La nueva contraseña cumple las reglas de fuerza definidas.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Recibo un correo notificando el cambio.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
