// HU-39 | Cargos por retraso
// Épica 8: RENTAS Y PAGOS (COMPLEMENTO)
// Prioridad: Baja | Puntos: 3 | Horas: 12 | Trazabilidad: Complementa HU-08, HU-21
// Como Vendedor, quiero que el sistema aplique un cargo configurable por devolución tardía, para compensar el retraso.
//
// Tareas de la historia:
//  - Base de datos | Campo de cargo por retraso en la publicación | 1
//  - Backend | Cálculo del cargo al registrar la devolución | 4
//  - Frontend | Configuración del cargo y visualización del monto | 3
//  - Frontend | Indicador de vencimiento próximo/vencido en la renta activa (HU-12) | 2
//  - Pruebas | Pruebas de cálculo con distintos retrasos | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-39 Cargos por retraso', () {
    test('CA-01: Puedo configurar un cargo por retraso en mi publicación.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: El cargo se calcula automáticamente al registrar una devolución tardía.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: El Rentador ve en su renta activa la fecha de devolución y un indicador cuando faltan menos de 24 h o ya venció.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
