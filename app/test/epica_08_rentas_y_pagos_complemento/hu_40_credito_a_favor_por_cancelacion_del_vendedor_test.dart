// HU-40 | Crédito a favor por cancelación del Vendedor
// Épica 8: RENTAS Y PAGOS (COMPLEMENTO)
// Prioridad: Media | Puntos: 5 | Horas: 16 | Trazabilidad: Complementa HU-14, HU-15, HU-17
// Como Rentador, quiero recibir un saldo a favor cuando el Vendedor cancela una renta que ya pagué, para usarlo como descuento en mi próxima renta sin perder mi dinero.
//
// Tareas de la historia:
//  - Base de datos | Campo de saldo a favor y tabla de movimientos | 2
//  - Backend | Endpoint para que el Vendedor cancele una renta pagada: acredita saldo e invalida el QR | 4
//  - Backend | Aplicación del descuento en el pago de la renta | 3
//  - Frontend | Botón de cancelar con confirmación para el Vendedor | 2
//  - Frontend | Visualización del saldo y opción de aplicarlo al pagar | 3
//  - Pruebas | Pruebas de cancelación, acreditación y descuento | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-40 Crédito a favor por cancelación del Vendedor', () {
    test('CA-01: Cuando el Vendedor cancela una renta pagada antes de la entrega, recibo automáticamente un saldo a favor igual a lo que pagué.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: El boleto QR de esa renta queda invalidado.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Puedo ver mi saldo a favor y su historial de movimientos en mi perfil.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-04: Puedo aplicar mi saldo como descuento al pagar una renta.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-05: Cada movimiento de saldo queda registrado en la bitácora.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
