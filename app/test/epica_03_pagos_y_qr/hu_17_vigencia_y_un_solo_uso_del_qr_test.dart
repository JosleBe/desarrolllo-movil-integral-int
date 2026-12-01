// HU-17 | Vigencia y un solo uso del QR
// Épica 3: PAGOS Y QR
// Prioridad: Alta | Puntos: 5 | Horas: 11 | Trazabilidad: RNF-05, RN-06
// Como Sistema, quiero invalidar cada QR una vez procesado en su fase, para evitar duplicaciones y usos indebidos del boleto.
//
// Tareas de la historia:
//  - Backend | Invalidación del QR al procesar cada fase | 4
//  - Backend | Validación de fase y vigencia | 4
//  - Pruebas | Pruebas de reúso y QR vencido | 3

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-17 Vigencia y un solo uso del QR', () {
    test('CA-01: Tras procesar el QR en una fase, este vence automáticamente.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Un QR ya usado o vencido es rechazado con un mensaje claro en Recepción.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
