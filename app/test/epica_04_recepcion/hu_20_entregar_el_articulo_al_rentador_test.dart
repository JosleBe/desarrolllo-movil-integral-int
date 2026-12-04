// HU-20 | Entregar el artículo al Rentador
// Épica 4: RECEPCIÓN
// Prioridad: Alta | Puntos: 5 | Horas: 14 | Trazabilidad: RF-14, RN-05
// Como personal de Recepción, quiero entregar el artículo solo tras un escaneo exitoso del QR, para garantizar que lo recibe la persona correcta.
//
// Tareas de la historia:
//  - Backend | Bloqueo de entrega sin QR validado (RN-05) | 4
//  - Backend | Transiciones a ENTREGADA y EN RENTA | 3
//  - Frontend | Pantalla de entrega | 4
//  - Pruebas | Pruebas de entrega con y sin QR | 3

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-20 Entregar el artículo al Rentador', () {
    test('CA-01: Sin escaneo exitoso del QR, el sistema no permite registrar la entrega.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Tras la entrega, la renta pasa a ENTREGADA y luego a EN RENTA.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
