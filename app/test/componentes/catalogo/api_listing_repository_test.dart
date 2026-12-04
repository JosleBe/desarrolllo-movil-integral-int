import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/data/api_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/catalog_filters.dart';
import 'package:sruu/features/catalog/domain/listing_repository.dart';

class _Reply {
  const _Reply(this.status, [this.body]);
  final int status;
  final Object? body;
}

class _FakeServer implements HttpClientAdapter {
  final Map<String, _Reply> routes = {};
  final List<RequestOptions> requests = [];
  bool offline = false;

  Map<String, dynamic> bodyOf(String key) {
    final request = requests.lastWhere((r) => '${r.method} ${r.path}' == key);
    return request.data as Map<String, dynamic>;
  }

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
        routes['${options.method} ${options.path}'] ?? const _Reply(404);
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

Map<String, dynamic> _listingJson({
  String id = 'listing-1',
  String title = 'Calculadora científica',
  String category = 'Calculadora',
  String condition = 'BUEN_ESTADO',
  String status = 'ACTIVE',
  bool available = true,
  bool featured = false,
}) => {
  'id': id,
  'ownerId': 'seller-1',
  'ownerName': 'Laura M.',
  'title': title,
  'description': 'Para prácticas de cálculo',
  'category': category,
  'condition': condition,
  'minPrice': 25,
  'available': available,
  'status': status,
  'featured': featured,
  'lateFee': 0,
  'prices': [
    {'period': 'DAY', 'amount': 25},
    {'period': 'WEEK', 'amount': 100},
  ],
  'imageUrls': ['https://example.com/foto.jpg'],
};

void main() {
  late _FakeServer server;
  late ApiListingRepository repository;

  setUp(() {
    server = _FakeServer();
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..httpClientAdapter = server;
    repository = ApiListingRepository(dio);
  });

  test('busca con filtros y traduce la publicación completa', () async {
    server.routes['GET /listings'] = _Reply(200, [_listingJson()]);

    final listings = await repository.search(
      const CatalogFilters(
        query: ' calculadora ',
        category: Category.calculator,
        minPrice: 10,
        maxPrice: 50,
        period: RentalPeriod.day,
        onlyAvailable: true,
      ),
    );

    final listing = listings.single;
    expect(listing.id, 'listing-1');
    expect(listing.category, Category.calculator);
    expect(listing.condition, ItemCondition.good);
    expect(listing.status, ListingStatus.active);
    expect(listing.prices.map((price) => price.period), [
      RentalPeriod.day,
      RentalPeriod.week,
    ]);
    expect(listing.imageUrls.single, 'https://example.com/foto.jpg');

    final params = server.requests.single.queryParameters;
    expect(params['q'], 'calculadora');
    expect(params['category'], 'Calculadora');
    expect(params['period'], 'day');
    expect(params['available'], true);
  });

  test('crea con el contrato del backend y devuelve la publicación', () async {
    server.routes['POST /listings'] = _Reply(201, _listingJson());

    final listing = await repository.create(
      ownerId: 'seller-1',
      ownerName: 'Laura M.',
      draft: const ListingDraft(
        title: ' Calculadora ',
        description: ' Para prácticas ',
        category: Category.calculator,
        condition: ItemCondition.good,
        prices: [PriceOption(period: RentalPeriod.day, amount: 25)],
        imageUrls: ['https://example.com/foto.jpg'],
      ),
    );

    expect(listing.title, 'Calculadora científica');
    expect(server.bodyOf('POST /listings'), {
      'title': 'Calculadora',
      'description': 'Para prácticas',
      'category': 'calculator',
      'condition': 'good',
      'prices': [
        {'period': 'DAY', 'amount': 25.0},
      ],
      'imageUrls': ['https://example.com/foto.jpg'],
      // HU-39: el cargo por retraso viaja con la publicación (25 por omisión).
      'lateFee': 25.0,
    });
  });

  test('lista mis publicaciones y cambia estado', () async {
    server.routes['GET /listings/mine'] = _Reply(200, [
      _listingJson(status: 'PAUSED'),
    ]);
    server.routes['PATCH /listings/listing-1/status'] = _Reply(
      200,
      _listingJson(),
    );

    final mine = await repository.listByOwner('seller-1');
    expect(mine.single.status, ListingStatus.paused);

    final active = await repository.setStatus(
      listingId: 'listing-1',
      ownerId: 'seller-1',
      status: ListingStatus.active,
    );
    expect(active.status, ListingStatus.active);
    expect(server.bodyOf('PATCH /listings/listing-1/status'), {
      'status': 'ACTIVE',
    });
  });

  test('traduce permisos, conflictos, ausencia y red', () async {
    server.routes['PATCH /listings/listing-1'] = const _Reply(403);
    server.routes['DELETE /listings/listing-1'] = const _Reply(409);

    await expectLater(
      repository.update(
        listingId: 'listing-1',
        ownerId: 'otro',
        draft: const ListingDraft(
          title: 'Título',
          description: 'Descripción',
          category: Category.other,
          condition: ItemCondition.used,
          prices: [PriceOption(period: RentalPeriod.day, amount: 1)],
        ),
      ),
      throwsA(isA<NotListingOwner>()),
    );
    await expectLater(
      repository.delete(listingId: 'listing-1', ownerId: 'otro'),
      throwsA(isA<ListingHasActiveRentals>()),
    );

    expect(await repository.findById('inexistente'), isNull);

    server.offline = true;
    await expectLater(
      repository.search(const CatalogFilters()),
      throwsA(isA<CatalogNetworkError>()),
    );
  });
}
