import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/data/api_audit_repository.dart';
import 'package:sruu/features/admin/data/api_incidence_repository.dart';
import 'package:sruu/features/admin/domain/admin_repositories.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/domain/incidence.dart';
import 'package:sruu/features/reception/data/api_qr_validator.dart';
import 'package:sruu/features/reception/domain/qr_validation.dart';
import 'package:sruu/features/rentals/domain/qr_ticket.dart';

import '../_support/fake_api_server.dart';

/// Validación de QR (HU-17/18), incidencias (HU-22/23) y bitácora (HU-26)
/// contra la API.
void main() {
  late FakeApiServer server;

  setUp(() => server = FakeApiServer());

  group('Validación del QR en el servidor', () {
    test('un QR válido trae la renta y conserva el payload para entregar',
        () async {
      server.on('POST', '/reception/qr/validate', 200,
          {'rentalId': 'r-1', 'phase': 'PICKUP', 'latencyMillis': 4});
      server.on('GET', '/rentals/r-1', 200, rentalJson());

      final result = await ApiQrValidator(server.dio())
          .validateAny('  SRUU|t|PICKUP|s  ');

      expect(result, isA<QrValid>());
      final valid = result as QrValid;
      expect(valid.rental.renterName, 'Rubén');
      expect(valid.token, 'SRUU|t|PICKUP|s');
      expect(valid.phase, QrPhase.pickup);
    });

    test('cada rechazo del servidor se traduce a un motivo claro', () async {
      final validator = ApiQrValidator(server.dio());
      const cases = {
        'QR_MALFORMED': QrRejectionReason.malformed,
        'QR_BAD_SIGNATURE': QrRejectionReason.badSignature,
        'QR_WRONG_PHASE': QrRejectionReason.wrongPhase,
        'QR_EXPIRED': QrRejectionReason.expired,
        'QR_ALREADY_USED': QrRejectionReason.alreadyUsed,
      };
      for (final entry in cases.entries) {
        server.on('POST', '/reception/qr/validate', 422,
            {'code': entry.key, 'message': 'x'});
        final result = await validator.validateAny('x');
        expect((result as QrRejected).reason, entry.value, reason: entry.key);
      }
      server.on('POST', '/reception/qr/validate', 404, {'code': 'QR_NOT_FOUND'});
      expect(
        ((await validator.validateAny('x')) as QrRejected).reason,
        QrRejectionReason.notFound,
      );
    });

    test('pedir la fase de devolución con un QR de entrega se rechaza',
        () async {
      server.on('POST', '/reception/qr/validate', 200,
          {'rentalId': 'r-1', 'phase': 'PICKUP'});
      final result =
          await ApiQrValidator(server.dio()).validateForReturn('SRUU|t|PICKUP|s');
      expect((result as QrRejected).reason, QrRejectionReason.wrongPhase);
    });
  });

  group('Incidencias', () {
    final incidentJson = {
      'id': 'i-1',
      'rentalId': 'r-1',
      'rentalTitle': 'Calculadora',
      'type': 'DAMAGE',
      'status': 'OPEN',
      'description': 'Pantalla rota',
      'reporterName': 'Recepción',
      'createdAt': '2026-11-03T16:00:00Z',
    };

    test('reportar envía tipo y descripción', () async {
      server.on('POST', '/rentals/r-1/incidents', 201, incidentJson);
      final incidence = await ApiIncidenceRepository(server.dio()).report(
        const IncidenceDraft(
          rentalId: 'r-1',
          rentalTitle: 'Calculadora',
          type: IncidenceType.notDelivered,
          description: '  Pantalla rota ',
          reportedBy: 'Recepción',
        ),
      );
      expect(server.bodyOf('POST', '/rentals/r-1/incidents'),
          {'type': 'NOT_DELIVERED', 'description': 'Pantalla rota'});
      expect(incidence.isOpen, isTrue);
      expect(incidence.rentalTitle, 'Calculadora');
    });

    test('revisar y resolver usan el estado y la resolución', () async {
      final repo = ApiIncidenceRepository(server.dio());
      server.on('PATCH', '/admin/incidents/i-1', 200,
          {...incidentJson, 'status': 'IN_REVIEW'});
      final inReview = await repo.updateStatus(
        incidenceId: 'i-1',
        status: IncidenceStatus.inReview,
        changedBy: 'Admin',
      );
      expect(server.bodyOf('PATCH', '/admin/incidents/i-1'),
          {'status': 'IN_REVIEW'});
      expect(inReview.status, IncidenceStatus.inReview);

      server.on('PATCH', '/admin/incidents/i-1', 200, {
        ...incidentJson,
        'status': 'RESOLVED',
        'resolution': 'Se repuso',
        'resolvedAt': '2026-11-04T10:00:00Z',
      });
      final resolved = await repo.resolve(
        incidenceId: 'i-1',
        resolution: ' Se repuso ',
        resolvedBy: 'Admin',
      );
      expect(server.bodyOf('PATCH', '/admin/incidents/i-1'),
          {'status': 'RESOLVED', 'resolution': 'Se repuso'});
      expect(resolved.isOpen, isFalse);
      expect(resolved.resolution, 'Se repuso');
    });
  });

  group('Bitácora', () {
    test('la app no escribe la bitácora: la registra el servidor', () async {
      final repo = ApiAuditRepository(server.dio());
      await repo.record(AuditEntry(
        id: repo.generateId(),
        actor: 'App',
        action: AuditAction.creditMovement,
        target: 'x',
        timestamp: DateTime.now(),
      ));
      expect(server.requests, isEmpty);
    });

    test('consulta con filtros y traduce las acciones del servidor', () async {
      server.on('GET', '/admin/audit', 200, [
        {
          'id': 'a1', 'actorName': 'Admin', 'action': 'PERMISSION_SUSPENDED',
          'targetType': 'USER', 'targetId': 'u-9', 'previousState': 'Vendedor: Activo',
          'newState': 'Vendedor: Suspendido', 'reason': 'Retrasos',
          'createdAt': '2026-11-03T16:00:00Z',
        },
        {
          'id': 'a2', 'actorName': 'Recepción', 'action': 'RENTAL_DELIVERED',
          'targetType': 'RENTAL', 'targetId': 'r-1', 'createdAt': '2026-11-03T17:00:00Z',
        },
      ]);
      final repo = ApiAuditRepository(server.dio());

      final suspended = await repo.query(AuditFilters(
        actor: 'Admin',
        action: AuditAction.permissionSuspended,
        from: DateTime(2026, 11, 3),
      ));

      expect(server.last('GET', '/admin/audit').queryParameters,
          {'actor': 'Admin', 'from': '2026-11-03'});
      expect(suspended.single.reason, 'Retrasos');
      expect(suspended.single.subjectId, 'u-9',
          reason: 'el usuario ve el motivo de su suspensión (HU-24)');
      final all = await repo.query(const AuditFilters());
      expect(all.last.action, AuditAction.rentalChanged);
    });
  });
}
