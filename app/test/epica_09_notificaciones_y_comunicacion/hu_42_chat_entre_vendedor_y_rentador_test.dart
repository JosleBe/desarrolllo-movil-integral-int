// HU-42 | Chat entre Vendedor y Rentador
// Épica 9: NOTIFICACIONES Y COMUNICACIÓN
// Prioridad: Baja | Puntos: 8 | Horas: 26 | Trazabilidad: Complementa HU-13, HU-20, HU-46
// Como usuario, quiero comunicarme dentro de la app con la otra parte de una renta, para coordinar la entrega sin compartir mi número.
//
// Tareas de la historia:
//  - Base de datos | Modelo de conversaciones y mensajes | 3
//  - Backend | Servicio de mensajería en tiempo real | 8
//  - Frontend | Pantallas de lista de chats y conversación | 8
//  - Backend | Integración del reporte de mensajes con moderación | 3
//  - Pruebas | Pruebas de mensajería y cierre del chat | 4

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-42 Chat entre Vendedor y Rentador', () {
    test('CA-01: Puedo chatear con la otra parte de una renta sin compartir mi número.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: El chat solo existe mientras haya una solicitud o renta activa.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Puedo reportar un mensaje, que llega a moderación.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
