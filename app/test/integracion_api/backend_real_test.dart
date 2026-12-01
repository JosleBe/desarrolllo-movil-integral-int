import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/data/api_audit_repository.dart';
import 'package:sruu/features/admin/data/api_incidence_repository.dart';
import 'package:sruu/features/admin/domain/admin_repositories.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/domain/incidence.dart';
import 'package:sruu/features/catalog/data/api_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/listing_repository.dart';
import 'package:sruu/features/reception/data/api_qr_validator.dart';
import 'package:sruu/features/reception/domain/qr_validation.dart';
import 'package:sruu/features/rentals/data/api_rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/reports/data/api_report_repository.dart';
import 'package:sruu/features/reports/domain/report.dart';
import 'package:sruu/features/reviews/data/api_review_repository.dart';

/// Recorrido completo de la app contra un backend real con datos demo.
///
/// Se omite salvo que se indique el servidor:
/// ```bash
/// SRUU_SEED_DEMO=true SERVER_PORT=18080 ./mvnw spring-boot:test-run   # en backend/
/// SRUU_E2E_API=http://localhost:18080/api flutter test test/integracion_api/backend_real_test.dart
/// ```
void main() {
  final baseUrl = Platform.environment['SRUU_E2E_API'];

  Future<Dio> session(String email, String password) async {
    final dio = Dio(BaseOptions(baseUrl: baseUrl!));
    final res = await dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'email': email, 'password': password},
    );
    dio.options.headers['Authorization'] = 'Bearer ${res.data!['accessToken']}';
    return dio;
  }

  test(
    'publicar → rentar → QR → Recepción → reseña → auditoría con la API real',
    () async {
      final seller = await session('pedro@utez.edu.mx', 'pedro1234');
      final renter = await session('laura@utez.edu.mx', 'laura1234');
      final operator = await session('demo@utez.edu.mx', 'demo1234');

      // HU-09: la foto se sube y el servidor la optimiza.
      final photo = File(
        '${(await Directory.systemTemp.createTemp('sruu-e2e')).path}/foto.png',
      )..writeAsBytesSync(_tinyPng);
      final listing = await ApiListingRepository(seller).create(
        ownerId: '',
        ownerName: '',
        draft: ListingDraft(
          title: 'Osciloscopio e2e ${DateTime.now().millisecondsSinceEpoch}',
          description: 'Prueba de extremo a extremo',
          category: Category.multimeter,
          condition: ItemCondition.good,
          prices: const [PriceOption(period: RentalPeriod.day, amount: 60)],
          imageUrls: [photo.path],
          lateFeePerDay: 20,
        ),
      );
      expect(listing.imageUrls.single, contains('/media/'));

      // HU-13, HU-38, HU-14/15.
      final rentals = ApiRentalRepository(renter);
      final start = DateTime.now().add(const Duration(days: 1));
      final requested = await rentals.request(
        renterId: '',
        renterName: '',
        request: RentalRequest(
          listingId: listing.id,
          period: RentalPeriod.day,
          startDate: start,
          endDate: start.add(const Duration(days: 2)),
        ),
      );
      expect(requested.status, RentalStatus.pendingApproval);
      expect(requested.amount, 120);
      await ApiRentalRepository(seller).approve(rentalId: requested.id);
      await expectLater(
        rentals.pay(rentalId: requested.id, forceSuccess: false),
        throwsA(isA<PaymentFailed>()),
      );
      final paid = await rentals.pay(rentalId: requested.id);
      expect(paid.status, RentalStatus.confirmed);
      final pickupQr = paid.activeTicket!.payload;

      // HU-18 a HU-21 desde Recepción.
      final validator = ApiQrValidator(operator);
      final scan = await validator.validateForPickup(pickupQr);
      expect((scan as QrValid).rental.renterName, 'Laura M.');
      final reception = ApiRentalRepository(operator);
      await reception.receiveFromSeller(
        rentalId: paid.id,
        itemCondition: 'Completo',
        receivedBy: '',
      );
      await reception.deliverToRenter(rentalId: paid.id, scannedToken: scan.token!);
      expect(
        ((await validator.validateAny(pickupQr)) as QrRejected).reason,
        QrRejectionReason.alreadyUsed,
      );
      final onRent = await rentals.findById(paid.id);
      expect(onRent!.activeTicket!.payload, contains('|RETURN|'));
      final returned = await reception.registerReturn(
        rentalId: paid.id,
        itemCondition: 'Sin daños',
        returnedAt: onRent.dueAt.add(const Duration(days: 1)),
      );
      expect(returned.status, RentalStatus.returned);
      expect(returned.lateFee, greaterThan(0));
      final finished = await reception.returnToSeller(
        rentalId: paid.id,
        handledBy: '',
      );
      expect(finished.status, RentalStatus.finished);

      // HU-43/45 y HU-46.
      final review = await ApiReviewRepository(renter).create(
        rental: finished,
        reviewerId: '',
        reviewerName: '',
        rating: 5,
        comment: 'Excelente',
      );
      final replied = await ApiReviewRepository(seller).reply(
        reviewId: review.id,
        sellerId: '',
        reply: '¡Gracias!',
      );
      expect(replied.hasReply, isTrue);
      final report = await ApiReportRepository(renter).create(
        type: ReportType.listing,
        targetId: listing.id,
        targetLabel: listing.title,
        reason: 'Prueba de moderación',
        reporterId: '',
        reporterName: '',
      );
      expect(report.isPending, isTrue);

      // HU-22/23: una incidencia sobre otra renta en curso.
      final second = await rentals.request(
        renterId: '',
        renterName: '',
        request: RentalRequest(
          listingId: listing.id,
          period: RentalPeriod.day,
          startDate: start.add(const Duration(days: 10)),
          endDate: start.add(const Duration(days: 11)),
        ),
      );
      await ApiRentalRepository(seller).approve(rentalId: second.id);
      await rentals.pay(rentalId: second.id);
      final incidents = ApiIncidenceRepository(operator);
      final incidence = await incidents.report(IncidenceDraft(
        rentalId: second.id,
        rentalTitle: listing.title,
        type: IncidenceType.delay,
        description: 'El Vendedor no trajo el artículo',
        reportedBy: '',
      ));
      final resolved = await incidents.resolve(
        incidenceId: incidence.id,
        resolution: 'Se reembolsó',
        resolvedBy: '',
      );
      expect(resolved.status, IncidenceStatus.resolved);
      expect((await rentals.findById(second.id))!.status, RentalStatus.incident);

      // HU-26 y HU-47.
      final audit = await ApiAuditRepository(operator).query(const AuditFilters());
      expect(audit.map((e) => e.action), containsAll([
        AuditAction.listingChanged,
        AuditAction.rentalChanged,
        AuditAction.incidenceResolved,
        AuditAction.reviewActivity,
      ]));
      final all = await reception.listAll();
      expect(all.map((r) => r.id), containsAll([paid.id, second.id]));
      final earnings = await ApiRentalRepository(seller).getSellerEarnings(
        ownerId: '',
      );
      expect(earnings.totalEarnings, greaterThanOrEqualTo(120));
    },
    skip: baseUrl == null ? 'Define SRUU_E2E_API para probar contra el backend' : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

/// PNG de 1x1 píxeles.
const _tinyPng = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
  0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];
