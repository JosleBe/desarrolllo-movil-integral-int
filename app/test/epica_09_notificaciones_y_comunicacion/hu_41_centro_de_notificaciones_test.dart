// HU-41 | Centro de notificaciones
// Épica 9: NOTIFICACIONES Y COMUNICACIÓN
// Prioridad: Media | Puntos: 2 | Horas: 9 | Trazabilidad: Complementa HU-13, HU-22, HU-52
// Como usuario, quiero un historial de notificaciones con estado leído/no leído, para revisar lo que me perdí.
//
// Tareas de la historia:
//  - Backend | Endpoints de listado y marcar como leída (usa la tabla de avisos de HU-52) | 3
//  - Frontend | Pantalla del centro de notificaciones | 4
//  - Pruebas | Pruebas de lectura y contador | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-41 Centro de notificaciones', () {
    test('CA-01: Veo el historial de los avisos que genera la app (aprobación o rechazo de solicitudes, pagos, devoluciones, saldo a favor y cargos por retraso).', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Veo cuáles están leídas y cuáles no, con un contador de no leídas.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Al tocar un aviso se marca como leído y voy a la renta correspondiente.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
