import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Respuesta preparada para una ruta del servidor falso.
class FakeReply {
  const FakeReply(this.status, [this.body]);
  final int status;
  final Object? body;
}

/// Servidor HTTP falso para probar los repositorios de API sin backend:
/// responde por `MÉTODO /ruta` y registra cada petición para verificar lo
/// que la app envía (cuerpo, consulta y archivos).
class FakeApiServer implements HttpClientAdapter {
  final Map<String, FakeReply> routes = {};
  final List<RequestOptions> requests = [];
  bool offline = false;

  Dio dio() => Dio(BaseOptions(baseUrl: 'http://sruu.test/api'))
    ..httpClientAdapter = this;

  void on(String method, String path, int status, [Object? body]) =>
      routes['$method $path'] = FakeReply(status, body);

  RequestOptions last(String method, String path) =>
      requests.lastWhere((r) => r.method == method && r.path == path);

  Map<String, dynamic> bodyOf(String method, String path) =>
      last(method, path).data as Map<String, dynamic>;

  bool called(String method, String path) =>
      requests.any((r) => r.method == method && r.path == path);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'sin red',
      );
    }
    final reply =
        routes['${options.method} ${options.path}'] ??
        const FakeReply(404, {'code': 'NOT_FOUND', 'message': 'No existe'});
    return ResponseBody.fromString(
      reply.body == null ? '' : jsonEncode(reply.body),
      reply.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Renta tal como la devuelve `GET /rentals/{id}` del backend.
Map<String, dynamic> rentalJson({
  String id = 'r-1',
  String status = 'CONFIRMED',
  String? paymentReference = 'PAY-1',
  List<Map<String, dynamic>> history = const [],
}) => {
  'id': id,
  'listingId': 'l-1',
  'listingTitle': 'Calculadora',
  'renterId': 'u-renter',
  'renterName': 'Rubén',
  'ownerId': 'u-owner',
  'ownerName': 'Valeria',
  'period': 'DAY',
  'startAt': '2026-11-04T16:00:00Z',
  'dueAt': '2026-11-06T16:00:00Z',
  'amount': 120,
  'status': status,
  'paymentReference': ?paymentReference,
  if (paymentReference != null) 'paidAt': '2026-11-03T16:00:00Z',
  'lateFee': 0,
  'qrInvalidated': false,
  'creditApplied': false,
  'history': history,
};
