// HU-51 | Permisos de cámara para el QR
// Épica 12: EXPERIENCIA DE USUARIO Y TRANSVERSALES
// Prioridad: Alta | Puntos: 2 | Horas: 8 | Trazabilidad: Complementa HU-18
// Como usuario, quiero que la app solicite y explique el permiso de cámara de forma clara, para poder escanear QR (HU-18) con confianza.
//
// Tareas de la historia:
//  - Frontend | Solicitud de permiso con permission_handler | 2
//  - Frontend | Pantalla explicativa y acceso a ajustes | 2
//  - Frontend | Integración con mobile_scanner | 2
//  - Pruebas | Pruebas con permiso concedido, denegado y bloqueado | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-51 Permisos de cámara para el QR', () {
    test('CA-01: La app me explica por qué necesita la cámara antes de pedir el permiso.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Si lo niego, puedo abrir los ajustes del sistema para habilitarlo.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
