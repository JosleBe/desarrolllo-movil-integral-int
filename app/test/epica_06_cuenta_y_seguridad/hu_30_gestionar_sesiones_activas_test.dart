// HU-30 | Gestionar sesiones activas
// Épica 6: CUENTA Y SEGURIDAD
// Prioridad: Baja | Puntos: 3 | Horas: 12 | Trazabilidad: Complementa HU-03; RNF-02
// Como usuario, quiero ver mis dispositivos con sesión abierta y cerrarlos de forma remota, para detectar accesos no autorizados.
//
// Tareas de la historia:
//  - Base de datos | Tabla/registro de sesiones por dispositivo | 2
//  - Backend | Endpoints para listar e invalidar sesiones | 4
//  - Frontend | Pantalla de sesiones activas | 4
//  - Pruebas | Pruebas de invalidación remota | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-30 Gestionar sesiones activas', () {
    test('CA-01: Puedo ver mis dispositivos con sesión abierta, con fecha y último acceso.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Puedo cerrar una sesión de forma remota y queda invalidada de inmediato.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
