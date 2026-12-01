// HU-22 | Reportar una incidencia
// Épica 5: ADMIN E INCIDENCIAS
// Prioridad: Alta | Puntos: 5 | Horas: 17 | Trazabilidad: RF-16
// Como Vendedor, Rentador o Recepción, quiero registrar un reporte de daño, demora o artículo faltante, para dejar constancia y que el caso sea atendido.
//
// Tareas de la historia:
//  - Base de datos | Modelo de incidencias | 3
//  - Backend | Creación de incidencia y transición a INCIDENCIA | 4
//  - Backend | Notificaciones a los involucrados | 3
//  - Frontend | Formulario de reporte | 4
//  - Pruebas | Pruebas por tipo de incidencia | 3

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-22 Reportar una incidencia', () {
    test('CA-01: Puedo elegir el tipo de incidencia (daño, demora, faltante o no entregado) y adjuntar descripción.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Al registrarla, la renta pasa a estado INCIDENCIA.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Los involucrados reciben una notificación.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
