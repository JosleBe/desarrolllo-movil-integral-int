// HU-14 | Pagar la renta
// Épica 3: PAGOS Y QR
// Prioridad: Alta | Puntos: 8 | Horas: 21 | Trazabilidad: RF-10
// Como Rentador, quiero pagar mi renta mediante la pasarela de pagos, para confirmar mi reserva.
//
// Tareas de la historia:
//  - Backend | Integración con la pasarela de pagos | 8
//  - Backend | Registro del pago y transiciones PAGADA y CONFIRMADA | 4
//  - Frontend | Flujo de pago y reintento | 5
//  - Pruebas | Pruebas de pago exitoso y fallido | 4

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-14 Pagar la renta', () {
    test('CA-01: Con un pago exitoso, la renta pasa a PAGADA y luego a CONFIRMADA.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Si el pago falla, la renta permanece sin confirmar y puedo reintentar.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Cada pago queda registrado con fecha, monto y referencia.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
