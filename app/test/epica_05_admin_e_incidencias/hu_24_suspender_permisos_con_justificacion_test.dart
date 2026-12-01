// HU-24 | Suspender permisos con justificación
// Épica 5: ADMIN E INCIDENCIAS
// Prioridad: Alta | Puntos: 5 | Horas: 14 | Trazabilidad: RF-17, RN-02, RN-03
// Como Administrador, quiero suspender el permiso de Rentador o de Vendedor de un usuario, para aplicar sanciones ante incumplimientos.
//
// Tareas de la historia:
//  - Backend | Endpoint de suspensión con motivo obligatorio (RN-03) | 4
//  - Backend | Aislamiento de efectos por permiso (RN-02) | 3
//  - Frontend | Ventana de suspensión y aviso al usuario | 4
//  - Pruebas | Pruebas de independencia de permisos | 3

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-24 Suspender permisos con justificación', () {
    test('CA-01: El sistema exige registrar el motivo; sin motivo no se puede suspender.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Suspender un permiso no afecta automáticamente al otro permiso.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: El usuario ve el estado de su permiso suspendido y el motivo.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
