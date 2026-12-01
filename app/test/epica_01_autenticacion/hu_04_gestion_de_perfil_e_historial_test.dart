// HU-04 | Gestión de perfil e historial
// Épica 1: AUTENTICACIÓN
// Prioridad: Media | Puntos: 3 | Horas: 14 | Trazabilidad: Sección 4 y 5 (Perfil Restringido)
// Como Usuario Base, quiero consultar y editar mi perfil y ver mi historial general, para mantener mis datos actualizados y revisar mi actividad en la plataforma.
//
// Tareas de la historia:
//  - Backend | Endpoints para consultar y editar perfil | 3
//  - Backend | Endpoint de historial general | 3
//  - Frontend | Vista de perfil | 3
//  - Frontend | Vista de historial con estados | 3
//  - Pruebas | Pruebas de permisos y solo lectura | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-04 Gestión de perfil e historial', () {
    test('CA-01: Puedo editar mis datos de contacto, pero no el correo institucional.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: El historial muestra mis rentas y publicaciones con su estado actual.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Un usuario con permisos inactivos puede navegar el perfil y el historial en modo solo lectura.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
