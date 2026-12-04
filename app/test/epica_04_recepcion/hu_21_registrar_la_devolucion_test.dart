// HU-21 | Registrar la devolución
// Épica 4: RECEPCIÓN
// Prioridad: Alta | Puntos: 5 | Horas: 15 | Trazabilidad: RF-15, RF-16
// Como personal de Recepción, quiero registrar la devolución del Rentador y el retorno del artículo al Vendedor, para cerrar el ciclo de la renta y liberar el pago.
//
// Tareas de la historia:
//  - Backend | Registro de devolución y retorno (DEVUELTA y FINALIZADA) | 5
//  - Frontend | Pantalla de devolución con acceso a incidencia | 5
//  - Base de datos | Historial de estado del artículo | 2
//  - Pruebas | Pruebas del cierre de renta | 3

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-21 Registrar la devolución', () {
    test('CA-01: Al devolver, la renta pasa a DEVUELTA; al retornar al Vendedor, pasa a FINALIZADA.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Si detecto daño o faltantes, puedo abrir una incidencia desde la misma pantalla.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Quedan registrados fecha, hora y estado del artículo.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
