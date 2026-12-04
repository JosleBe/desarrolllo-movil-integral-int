// HU-19 | Recibir el artículo del Vendedor
// Épica 4: RECEPCIÓN
// Prioridad: Alta | Puntos: 5 | Horas: 13 | Trazabilidad: RF-13
// Como personal de Recepción, quiero registrar la recepción del artículo que deja el Vendedor, para resguardarlo hasta que lo retire el Rentador.
//
// Tareas de la historia:
//  - Backend | Endpoint de recepción y transición a EN RECEPCIÓN | 4
//  - Frontend | Formulario de recepción con estado del artículo | 4
//  - Base de datos | Registro de responsable, fecha y estado | 2
//  - Pruebas | Pruebas del flujo de recepción | 3

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-19 Recibir el artículo del Vendedor', () {
    test('CA-01: Tras el registro, la renta pasa a EN RECEPCIÓN.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Puedo anotar el estado del artículo en la recepción.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Queda registrado quién recibió, cuándo y en qué estado.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
