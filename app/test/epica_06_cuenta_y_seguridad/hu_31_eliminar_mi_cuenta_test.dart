// HU-31 | Eliminar mi cuenta
// Épica 6: CUENTA Y SEGURIDAD
// Prioridad: Media | Puntos: 3 | Horas: 12 | Trazabilidad: Complementa HU-04, HU-05
// Como usuario, quiero solicitar la eliminación de mi cuenta, para ejercer control sobre mis datos.
//
// Tareas de la historia:
//  - Backend | Endpoint de eliminación con validaciones de bloqueo | 4
//  - Backend | Anonimización/eliminación de datos asociados | 3
//  - Frontend | Pantalla de confirmación y mensajes de bloqueo | 3
//  - Pruebas | Pruebas de bloqueo y eliminación | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-31 Eliminar mi cuenta', () {
    test('CA-01: Puedo solicitar la eliminación de mi cuenta confirmando con mi contraseña.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: No puedo eliminarla si tengo rentas activas o incidencias abiertas.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Mis datos se eliminan o anonimizan según la política definida.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
