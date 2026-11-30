import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/account.dart';
import 'package:sruu/features/auth/domain/user.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/rentals/domain/notification_service.dart';

import 'fakes.dart';

void main() {
  const user = User(
    id: 'u-1',
    email: 'demo@utez.edu.mx',
    fullName: 'Demo',
    status: AccountStatus.verified,
  );

  ProviderContainer buildContainer({
    required NotificationEventStore store,
    required FakeAuthRepository repository,
  }) {
    return ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(() => FixedAuthController(user)),
        accountRepositoryProvider.overrideWithValue(repository),
        notificationEventStoreProvider.overrideWithValue(store),
      ],
    );
  }

  Future<int> unreadCount(ProviderContainer container) async {
    await container.read(notificationsProvider.future);
    return container.read(unreadNotificationsProvider);
  }

  test('reúne avisos del repositorio y de rentas con type y targetId', () async {
    final store = NotificationEventStore();
    store.add(
      NotificationRecord(
        id: 'rental-notification-0',
        userId: 'u-1',
        title: 'Crédito por cancelación',
        message: 'Se abonaron 50.00 a tu saldo.',
        type: AppNotificationType.credit,
        targetId: 'r-1',
        createdAt: DateTime(2026, 1, 2),
      ),
    );
    final repository = FakeAuthRepository([
      AppNotification(
        id: 'n-1',
        title: 'Aviso',
        message: 'Revisa tu cuenta.',
        createdAt: DateTime(2026, 1, 1),
      ),
    ]);
    final container = buildContainer(store: store, repository: repository);
    addTearDown(container.dispose);

    final items = await container.read(notificationsProvider.future);
    expect(items, hasLength(2));
    expect(items.first.targetId, 'r-1');
    expect(items.first.type, AppNotificationType.credit);
    expect(await unreadCount(container), 2);
  });

  test('marcar leído distingue avisos locales y del repositorio', () async {
    final store = NotificationEventStore();
    store.add(
      NotificationRecord(
        id: 'rental-notification-0',
        userId: 'u-1',
        title: 'Cargo por retraso',
        message: 'Cargo generado.',
        type: AppNotificationType.lateFee,
        targetId: 'r-2',
        createdAt: DateTime(2026, 1, 3),
      ),
    );
    final repository = FakeAuthRepository([
      AppNotification(
        id: 'n-1',
        title: 'Aviso',
        message: 'Revisa tu cuenta.',
        createdAt: DateTime(2026, 1, 1),
      ),
      AppNotification(
        id: 'n-2',
        title: 'Aviso leído',
        message: 'Ya visto.',
        createdAt: DateTime(2026, 1, 2),
        isRead: true,
      ),
    ]);
    final container = buildContainer(store: store, repository: repository);
    addTearDown(container.dispose);

    await container.read(markNotificationReadProvider)(
      'rental-notification-0',
    );
    expect(await unreadCount(container), 1);
    expect(repository.marked, isEmpty);

    await container.read(markNotificationReadProvider)('n-1');
    expect(await unreadCount(container), 0);
    expect(repository.marked, ['n-1']);
  });

  test('marcar todos deja el contador en cero', () async {
    final store = NotificationEventStore();
    store.add(
      NotificationRecord(
        id: 'rental-notification-0',
        userId: 'u-1',
        title: 'Devolución',
        message: 'Devolución registrada.',
        type: AppNotificationType.returned,
        targetId: 'r-3',
        createdAt: DateTime(2026, 1, 4),
      ),
    );
    final repository = FakeAuthRepository([
      AppNotification(
        id: 'n-1',
        title: 'Aviso',
        message: 'Revisa tu cuenta.',
        createdAt: DateTime(2026, 1, 1),
      ),
    ]);
    final container = buildContainer(store: store, repository: repository);
    addTearDown(container.dispose);

    await container.read(markAllNotificationsReadProvider)();
    expect(await unreadCount(container), 0);
    expect(repository.marked, ['n-1']);
  });
}
