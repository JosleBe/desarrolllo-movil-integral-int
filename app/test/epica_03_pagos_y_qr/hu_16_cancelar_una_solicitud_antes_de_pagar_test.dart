// HU-16 | Cancelar una solicitud antes de pagar
// Épica 3: PAGOS Y QR
// Prioridad: Media | Puntos: 2 | Horas: 9 | Trazabilidad: Flujo de estados, RN-04
// Como Rentador, quiero cancelar mi solicitud mientras no haya pagado, para liberar la reserva si ya no necesito el artículo.
//
// Tareas de la historia:
//  - Backend | Endpoint de cancelación (solo en SOLICITADA) | 3
//  - Backend | Liberación de disponibilidad | 2
//  - Frontend | Botón de cancelar con confirmación | 2
//  - Pruebas | Pruebas de estados permitidos | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-16 Cancelar una solicitud antes de pagar', () {
    test('CA-01: Dada una renta en estado SOLICITADA, cuando la cancelo, entonces pasa a CANCELADA.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: El artículo vuelve a estar disponible para esas fechas.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Después del pago ya no puedo cancelar desde esta opción.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
