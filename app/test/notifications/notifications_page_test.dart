import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/account.dart';
import 'package:sruu/features/auth/domain/user.dart';
import 'package:sruu/features/auth/presentation/notifications_page.dart';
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

  testWidgets('filtra no leídos, marca leído y abre la renta', (tester) async {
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
    final tapped = <AppNotification>[];
    final repository = FakeAuthRepository([
      AppNotification(
        id: 'n-1',
        title: 'Aviso leído',
        message: 'Ya revisado.',
        createdAt: DateTime(2026, 1, 1),
        isRead: true,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(() => FixedAuthController(user)),
          accountRepositoryProvider.overrideWithValue(repository),
          notificationEventStoreProvider.overrideWithValue(store),
          notificationTapHandlerProvider.overrideWithValue(
            (context, notification) => tapped.add(notification),
          ),
        ],
        child: const MaterialApp(home: NotificationsPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No leídos (1)'), findsOneWidget);
    expect(find.text('Nuevo'), findsOneWidget);

    await tester.tap(find.text('Crédito por cancelación'));
    await tester.pumpAndSettle();

    expect(tapped, hasLength(1));
    expect(tapped.single.targetId, 'r-1');
    expect(find.text('No leídos (0)'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'No leídos (0)'));
    await tester.pumpAndSettle();
    expect(find.text('No tienes avisos sin leer.'), findsOneWidget);
  });

  testWidgets('muestra estado vacío', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(() => FixedAuthController(user)),
          accountRepositoryProvider.overrideWithValue(FakeAuthRepository([])),
          notificationEventStoreProvider.overrideWithValue(
            NotificationEventStore(),
          ),
        ],
        child: const MaterialApp(home: NotificationsPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No tienes avisos.'), findsOneWidget);
  });
}
