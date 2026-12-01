// HU-38 | Rechazar o aceptar solicitudes de renta
// Épica 8: RENTAS Y PAGOS (COMPLEMENTO)
// Prioridad: Alta | Puntos: 3 | Horas: 12 | Trazabilidad: Complementa HU-13, HU-14, HU-16
// Como Vendedor, quiero aprobar o rechazar solicitudes antes del pago, para controlar a quién le presto mis artículos.
//
// Tareas de la historia:
//  - Backend | Endpoints de aprobación/rechazo y estado 'pendiente de aprobación' | 3
//  - Backend | Generar el aviso para el Rentador (usa los avisos de HU-52) | 1
//  - Frontend | Bandeja de solicitudes del Vendedor | 4
//  - Frontend | Mostrar estado y motivo en la solicitud del Rentador | 2
//  - Pruebas | Pruebas del flujo aprobación/rechazo | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-38 Rechazar o aceptar solicitudes de renta', () {
    test('CA-01: Puedo aprobar o rechazar una solicitud de renta antes del pago.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Al rechazar puedo indicar un motivo opcional.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: El Rentador ve en su solicitud si fue aprobada o rechazada, y el motivo si lo hay.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-04: El pago solo se habilita después de la aprobación.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
