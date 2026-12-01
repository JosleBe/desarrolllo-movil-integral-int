// HU-27 | Moderar el catálogo
// Épica 5: ADMIN E INCIDENCIAS
// Prioridad: Baja | Puntos: 3 | Horas: 11 | Trazabilidad: Sección 4 (Administrador), RNF-08
// Como Administrador, quiero revisar y pausar o retirar publicaciones inapropiadas, para mantener un catálogo confiable y acorde a la institución.
//
// Tareas de la historia:
//  - Backend | Endpoint de moderación con motivo | 3
//  - Frontend | Vista de moderación del catálogo | 4
//  - Backend | Notificación al Vendedor afectado | 2
//  - Pruebas | Pruebas de moderación y notificación | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-27 Moderar el catálogo', () {
    test('CA-01: Puedo pausar o eliminar cualquier publicación indicando el motivo.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: El Vendedor afectado recibe la notificación con el motivo.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
