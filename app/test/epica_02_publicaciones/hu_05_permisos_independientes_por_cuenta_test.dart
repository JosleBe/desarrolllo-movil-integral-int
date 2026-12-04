// HU-05 | Permisos independientes por cuenta
// Épica 2: PUBLICACIONES
// Prioridad: Alta | Puntos: 5 | Horas: 19 | Trazabilidad: RF-04, RNF-02, Matriz de permisos
// Como usuario, quiero que mis permisos de Rentador y Vendedor funcionen de forma independiente, para ver y usar únicamente los módulos que tengo habilitados.
//
// Tareas de la historia:
//  - Base de datos | Modelo de permisos Rentador/Vendedor independientes | 4
//  - Backend | Middleware de autorización por atributos (ABAC) | 5
//  - Frontend | Menús y rutas según permisos activos | 4
//  - Frontend | Vista de Perfil Restringido | 2
//  - Pruebas | Pruebas de las 4 combinaciones de la matriz | 4

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-05 Permisos independientes por cuenta', () {
    test('CA-01: Solo Rentador activo: puede buscar y rentar, sin acceso al módulo de publicación.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Solo Vendedor activo: puede publicar, sin poder rentar artículos de terceros.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Ambos activos: acceso completo. Ambos inactivos: solo navegación e historial.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-04: Los permisos se validan en el servidor, no solo en la interfaz.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
