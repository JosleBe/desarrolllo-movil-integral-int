import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/core/storage/token_storage.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/auth/data/mock_auth_repository.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/listing_repository.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';

void main() {
  test('la moderación notifica al Vendedor con el motivo (HU-27)', () async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    final tokenStorage = TokenStorage(const FlutterSecureStorage());
    final auth = MockAuthRepository(tokenStorage);
    final listings = MockListingRepository();
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        listingRepositoryProvider.overrideWithValue(listings),
      ],
    );
    addTearDown(container.dispose);

    final laura = await auth.login(
      email: 'laura@utez.edu.mx',
      password: 'laura1234',
    );
    final target = await listings.create(
      ownerId: laura.id,
      ownerName: laura.fullName,
      draft: const ListingDraft(
        title: 'Regla de dibujo',
        description: 'Regla metálica de 60 cm.',
        category: Category.drawingKit,
        condition: ItemCondition.good,
        prices: [
          PriceOption(period: RentalPeriod.week, amount: 30),
        ],
      ),
    );

    await auth.login(email: 'demo@utez.edu.mx', password: 'demo1234');
    await container.read(adminActionsProvider).moderatePause(
      listing: target,
      reason: 'Contenido no verificado',
    );

    await auth.login(email: 'laura@utez.edu.mx', password: 'laura1234');
    final notifications = await auth.listNotifications();
    final notice = notifications.firstWhere(
      (item) => item.title == 'Tu publicación fue pausada',
    );

    expect(notice.message, contains('Contenido no verificado'));
    expect(
      (await listings.findById(target.id))?.isActive,
      isFalse,
    );
  });
}
