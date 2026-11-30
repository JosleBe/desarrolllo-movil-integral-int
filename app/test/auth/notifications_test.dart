import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/core/storage/token_storage.dart';
import 'package:sruu/features/auth/data/mock_auth_repository.dart';
import 'package:sruu/features/auth/domain/account.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  MockAuthRepository buildRepository() =>
      MockAuthRepository(TokenStorage(const FlutterSecureStorage()));

  test('HU-52 los avisos guardan tipo y renta asociada', () async {
    final repository = buildRepository();
    await repository.login(email: 'demo@utez.edu.mx', password: 'demo1234');

    final seeded = await repository.listNotifications();
    final rentalNotice = seeded.firstWhere(
      (item) => item.type == NotificationType.rental,
    );
    expect(rentalNotice.rentalId, isNotNull);
    expect(rentalNotice.isRead, isFalse);

    await repository.notifyUser(
      userId: 'u-demo',
      title: 'Nueva renta',
      message: 'Tienes una renta pendiente.',
      type: NotificationType.rental,
      rentalId: 'r-2',
    );
    final created = (await repository.listNotifications()).firstWhere(
      (item) => item.title == 'Nueva renta',
    );
    expect(created.type, NotificationType.rental);
    expect(created.rentalId, 'r-2');
  });

  test('HU-52 la insignia cuenta avisos sin leer y se actualiza', () async {
    final auth = buildRepository();
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(auth)],
    );
    addTearDown(container.dispose);

    await container
        .read(authControllerProvider.notifier)
        .login(email: 'demo@utez.edu.mx', password: 'demo1234');
    await container.read(notificationsProvider.future);

    expect(container.read(unreadNotificationsCountProvider), 1);

    final unread = (await container.read(
      notificationsProvider.future,
    )).firstWhere((item) => !item.isRead);
    await container
        .read(accountActionsProvider)
        .markNotificationRead(unread.id);
    await container.read(notificationsProvider.future);

    expect(container.read(unreadNotificationsCountProvider), 0);
  });

  test('HU-52 un cambio de estado genera un aviso con su renta', () async {
    final auth = buildRepository();
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(auth)],
    );
    addTearDown(container.dispose);

    await container
        .read(authControllerProvider.notifier)
        .login(email: 'demo@utez.edu.mx', password: 'demo1234');
    await container.read(rentalRepositoryProvider).approve(rentalId: 'r-2');

    container.invalidate(notificationsProvider);
    final notices = await container.read(notificationsProvider.future);
    final approved = notices.firstWhere(
      (item) => item.title == 'Actualización de renta',
    );
    expect(approved.type, NotificationType.rental);
    expect(approved.rentalId, 'r-2');
  });
}
