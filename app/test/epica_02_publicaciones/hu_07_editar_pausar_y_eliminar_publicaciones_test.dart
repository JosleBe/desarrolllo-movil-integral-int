// HU-07 | Editar, pausar y eliminar publicaciones
// Épica 2: PUBLICACIONES
// Prioridad: Alta | Puntos: 3 | Horas: 16 | Trazabilidad: RF-05, RN-04
// Como Vendedor, quiero editar, pausar, reactivar o eliminar mis publicaciones, para controlar qué artículos están disponibles en cada momento.
//
// Tareas de la historia:
//  - Backend | Endpoints de editar, pausar, reactivar y eliminar | 5
//  - Backend | Regla: no eliminar con rentas activas o pendientes | 3
//  - Frontend | Panel de mis publicaciones | 5
//  - Pruebas | Pruebas de propiedad y de reglas de eliminación | 3

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-07 Editar, pausar y eliminar publicaciones', () {
    test('CA-01: Una publicación pausada no aparece como rentable en el catálogo.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: No puedo eliminar una publicación con rentas activas o pendientes; el sistema me lo indica.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Solo puedo modificar mis propias publicaciones.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
