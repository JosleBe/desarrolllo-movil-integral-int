import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/data/api_category_repository.dart';
import 'package:sruu/features/catalog/data/api_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/category.dart';
import 'package:sruu/features/catalog/domain/listing_repository.dart';
import 'package:sruu/features/reports/data/api_report_repository.dart';
import 'package:sruu/features/reports/domain/report.dart';
import 'package:sruu/features/reviews/data/api_review_repository.dart';
import 'package:sruu/features/reviews/domain/review_repository.dart';
import 'package:sruu/features/rentals/data/api_rental_repository.dart';

import '../_support/fake_api_server.dart';

Map<String, dynamic> _review({String? reply}) => {
  'id': 'rev-1',
  'rentalId': 'r-1',
  'reviewerId': 'u-renter',
  'reviewerName': 'Rubén',
  'sellerId': 'u-owner',
  'sellerName': 'Valeria',
  'listingId': 'l-1',
  'listingTitle': 'Calculadora',
  'rating': 5,
  'comment': 'Impecable',
  'createdAt': '2026-11-03T16:00:00Z',
  'reply': ?reply,
};

Map<String, dynamic> _listing({List<String> images = const []}) => {
  'id': 'l-1',
  'ownerId': 'u-owner',
  'ownerName': 'Valeria',
  'title': 'Calculadora',
  'description': 'Bien',
  'category': 'Calculadora',
  'condition': 'good',
  'minPrice': 30,
  'available': true,
  'status': 'ACTIVE',
  'featured': false,
  'lateFee': 15,
  'prices': [
    {'period': 'DAY', 'amount': 30},
  ],
  'imageUrls': images,
};

/// Reseñas (HU-43/45), reportes (HU-46), categorías (HU-34/48) y fotos de
/// publicaciones (HU-09) contra la API.
void main() {
  late FakeApiServer server;

  setUp(() => server = FakeApiServer());

  group('Reseñas', () {
    test('crear, listar por publicación y responder', () async {
      final repo = ApiReviewRepository(server.dio());
      server.on('POST', '/reviews', 200, _review());
      server.on('GET', '/listings/l-1/reviews', 200, [_review()]);
      server.on('POST', '/reviews/rev-1/reply', 200, _review(reply: '¡Gracias!'));
      server.on('GET', '/rentals/r-1', 200, rentalJson(status: 'COMPLETED'));

      final rental = ApiRentalRepository.rentalFromJson(
        rentalJson(status: 'COMPLETED'),
      );
      final created = await repo.create(
        rental: rental,
        reviewerId: 'u-renter',
        reviewerName: 'Rubén',
        rating: 5,
        comment: ' Impecable ',
      );
      expect(server.bodyOf('POST', '/reviews'),
          {'rentalId': 'r-1', 'rating': 5, 'comment': 'Impecable'});
      expect(created.sellerName, 'Valeria');
      expect((await repo.listForListing('l-1')).single.listingTitle, 'Calculadora');

      final replied = await repo.reply(
        reviewId: 'rev-1',
        sellerId: 'u-owner',
        reply: '¡Gracias!',
      );
      expect(replied.hasReply, isTrue);
      expect((await repo.findById('rev-1'))!.sellerReply, '¡Gracias!');
    });

    test('una segunda reseña es un duplicado y sin reseña es null', () async {
      final repo = ApiReviewRepository(server.dio());
      server.on('POST', '/reviews', 409,
          {'code': 'REVIEW_ALREADY_EXISTS', 'message': 'Ya existe'});
      final rental = ApiRentalRepository.rentalFromJson(
        rentalJson(status: 'COMPLETED'),
      );
      await expectLater(
        repo.create(
          rental: rental,
          reviewerId: 'u',
          reviewerName: 'R',
          rating: 4,
          comment: 'x',
        ),
        throwsA(isA<DuplicateReview>()),
      );
      expect(await repo.findByRental('r-1'), isNull);
    });
  });

  group('Reportes', () {
    test('envía tipo del servidor, objetivo, etiqueta y motivo', () async {
      server.on('POST', '/reports', 200, {
        'id': 'rep-1', 'type': 'PUBLICATION', 'targetId': 'l-1',
        'targetLabel': 'Calculadora', 'reason': 'Fotos falsas', 'status': 'PENDING',
        'reporterId': 'u-renter', 'reporterName': 'Rubén',
        'createdAt': '2026-11-03T16:00:00Z',
      });
      final report = await ApiReportRepository(server.dio()).create(
        type: ReportType.listing,
        targetId: 'l-1',
        targetLabel: 'Calculadora',
        reason: ' Fotos falsas ',
        reporterId: 'u-renter',
        reporterName: 'Rubén',
      );
      expect(server.bodyOf('POST', '/reports'), {
        'type': 'PUBLICATION',
        'targetId': 'l-1',
        'targetLabel': 'Calculadora',
        'reason': 'Fotos falsas',
      });
      expect(report.isPending, isTrue);
      expect(report.reporterName, 'Rubén');
    });

    test('la moderación resuelve o descarta', () async {
      server.on('PATCH', '/admin/reports/rep-1', 200, {
        'id': 'rep-1', 'type': 'MESSAGE', 'targetId': 'm-1', 'reason': 'x',
        'status': 'DISMISSED', 'createdAt': '2026-11-03T16:00:00Z',
      });
      final report = await ApiReportRepository(server.dio())
          .updateStatus(reportId: 'rep-1', status: ReportStatus.dismissed);
      expect(server.bodyOf('PATCH', '/admin/reports/rep-1'),
          {'status': 'DISMISSED'});
      expect(report.status, ReportStatus.dismissed);
      expect(report.type, ReportType.message);
    });
  });

  group('Categorías', () {
    test('catálogo con conteo y gestión con baja lógica', () async {
      final repo = ApiCategoryRepository(server.dio());
      final json = {
        'id': 'c-1', 'name': 'Calculadora', 'slug': 'calculator',
        'active': true, 'count': 3,
      };
      server.on('GET', '/categories', 200, [json]);
      server.on('GET', '/admin/categories', 200,
          [json, {...json, 'id': 'c-2', 'name': 'Vieja', 'slug': 'vieja', 'active': false}]);
      server.on('PATCH', '/admin/categories/c-1/active', 200, {...json, 'active': false});
      server.on('POST', '/admin/categories', 409, {'code': 'CATEGORY_EXISTS'});

      expect((await repo.listWithCounts()).single.count, 3);
      expect(await repo.listWithCounts(includeInactive: true), hasLength(2));
      final off = await repo.setActive(id: 'c-1', active: false, reason: 'Sin uso');
      expect(server.bodyOf('PATCH', '/admin/categories/c-1/active'),
          {'active': false, 'reason': 'Sin uso'});
      expect(off.active, isFalse);
      expect(off.catalogCategory, Category.calculator);
      await expectLater(
        repo.create(const CategoryDraft(name: 'Calculadora')),
        throwsA(isA<DuplicateCategory>()),
      );
    });
  });

  group('Fotos de la publicación (HU-09)', () {
    test('las fotos locales se suben y la publicación guarda sus URLs',
        () async {
      final dir = await Directory.systemTemp.createTemp('sruu-fotos');
      addTearDown(() => dir.delete(recursive: true));
      final photo = File('${dir.path}/frente.png')
        ..writeAsBytesSync(List<int>.filled(64, 7));
      server.on('POST', '/uploads/images', 201,
          {'url': 'https://cdn.sruu.test/sruu-images/abc.jpg', 'key': 'abc.jpg'});
      server.on('POST', '/listings', 201,
          _listing(images: ['https://cdn.sruu.test/sruu-images/abc.jpg']));

      final listing = await ApiListingRepository(server.dio()).create(
        ownerId: 'u-owner',
        ownerName: 'Valeria',
        draft: ListingDraft(
          title: 'Calculadora',
          description: 'Bien',
          category: Category.calculator,
          condition: ItemCondition.good,
          prices: const [PriceOption(period: RentalPeriod.day, amount: 30)],
          imageUrls: [photo.path, 'https://cdn.sruu.test/ya-subida.jpg'],
          lateFeePerDay: 15,
        ),
      );

      final upload = server.last('POST', '/uploads/images').data as FormData;
      expect(upload.files.single.key, 'file');
      expect(upload.files.single.value.filename, 'frente.png');
      expect(upload.files.single.value.contentType.toString(), 'image/png');
      final body = server.bodyOf('POST', '/listings');
      expect(body['imageUrls'], [
        'https://cdn.sruu.test/sruu-images/abc.jpg',
        'https://cdn.sruu.test/ya-subida.jpg',
      ]);
      expect(body['lateFee'], 15);
      expect(listing.lateFeePerDay, 15);
    });
  });
}
