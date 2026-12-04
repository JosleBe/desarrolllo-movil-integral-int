import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';

void main() {
  late MockListingRepository repository;

  setUp(() {
    repository = MockListingRepository();
  });

  test('marca y desmarca favoritos por usuario (HU-32)', () async {
    final listing = (await repository.listAll()).first;

    await repository.setFavorite(
      userId: 'u-demo',
      listingId: listing.id,
      favorite: true,
    );
    expect(await repository.listFavoriteIds('u-demo'), contains(listing.id));
    expect(await repository.listFavoriteIds('u-otro'), isEmpty);

    await repository.setFavorite(
      userId: 'u-demo',
      listingId: listing.id,
      favorite: false,
    );
    expect(await repository.listFavoriteIds('u-demo'), isEmpty);
  });

  test('expone destacados y relacionados sin repetir el actual (HU-35)',
      () async {
    final featured = await repository.featured();
    expect(featured, isNotEmpty);
    expect(featured.every((item) => item.featured), isTrue);

    final target = featured.first;
    final related = await repository.related(target.id);
    expect(related, isNotEmpty);
    expect(related.map((item) => item.id), isNot(contains(target.id)));
  });
}
