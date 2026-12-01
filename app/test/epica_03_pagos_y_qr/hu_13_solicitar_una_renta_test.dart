// HU-13 | Solicitar una renta
// Épica 3: PAGOS Y QR
// Prioridad: Alta | Puntos: 5 | Horas: 22 | Trazabilidad: RF-09, RN-04
// Como Rentador, quiero solicitar la renta de un artículo indicando fechas y horarios, para reservarlo para el momento en que lo necesito.
//
// Tareas de la historia:
//  - Base de datos | Modelo de renta y catálogo de estados | 4
//  - Backend | Endpoint de solicitud con validación de traslape de fechas | 6
//  - Backend | Transición a RECHAZADA y notificación | 3
//  - Frontend | Selección de fechas y horarios | 5
//  - Pruebas | Pruebas de concurrencia (RN-04) | 4

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-13 Solicitar una renta', () {
    test('CA-01: La solicitud crea una renta en estado SOLICITADA.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Dado que el artículo ya está reservado en ese lapso, cuando intento solicitarlo, entonces el sistema no lo permite.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Si el artículo se vuelve no disponible, la renta pasa a RECHAZADA y se me notifica.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
