// HU-06 | Publicar un útil
// Épica 2: PUBLICACIONES
// Prioridad: Alta | Puntos: 5 | Horas: 16 | Trazabilidad: RF-05
// Como Vendedor, quiero crear una publicación con nombre, descripción, categoría y estado del artículo, para ofrecer mi material académico en renta.
//
// Tareas de la historia:
//  - Base de datos | Modelo de publicación y categorías | 4
//  - Backend | Endpoint de creación de publicación | 4
//  - Frontend | Formulario de publicación | 5
//  - Pruebas | Pruebas de permiso y campos obligatorios | 3

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-06 Publicar un útil', () {
    test('CA-01: Dado el permiso de Vendedor activo, cuando completo los campos obligatorios, entonces la publicación se crea y aparece en el catálogo.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Dado que no tengo permiso de Vendedor activo, cuando intento acceder al módulo, entonces se me deniega el acceso.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
