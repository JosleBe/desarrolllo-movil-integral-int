// HU-52 | Avisos dentro de la app
// Épica 12: EXPERIENCIA DE USUARIO Y TRANSVERSALES
// Prioridad: Media | Puntos: 3 | Horas: 12 | Trazabilidad: Complementa HU-38, HU-41
// Como usuario, quiero ver avisos dentro de la app cuando cambie el estado de mis solicitudes y rentas, para enterarme sin tener que revisar cada pantalla.
//
// Tareas de la historia:
//  - Base de datos | Tabla de avisos (tipo, mensaje, leído, renta asociada) | 1
//  - Backend | Endpoint de avisos nuevos por usuario | 3
//  - Frontend | Consulta periódica y al volver a primer plano (Timer + WidgetsBindingObserver) | 3
//  - Frontend | Banner/SnackBar e insignia en la barra de navegación | 3
//  - Pruebas | Pruebas de avisos y navegación a la renta | 2

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU-52 Avisos dentro de la app', () {
    test('CA-01: Recibo un aviso dentro de la app cuando mi solicitud es aprobada o rechazada, se registra un pago o una devolución, recibo saldo a favor o se aplica un cargo por retraso.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-02: Veo una insignia con el número de avisos sin leer en la barra de navegación.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-03: Al tocar un aviso, voy a la pantalla de la renta correspondiente.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-04: Cada aviso se guarda para consultarlo después en el centro de notificaciones (HU-41).', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

    test('CA-05: La app revisa si hay avisos nuevos al abrirse y cada cierto tiempo mientras la uso.', () {
      // TODO: implementar la verificación de este criterio de aceptación.
    }, skip: 'Pendiente de implementar');

  });
}
