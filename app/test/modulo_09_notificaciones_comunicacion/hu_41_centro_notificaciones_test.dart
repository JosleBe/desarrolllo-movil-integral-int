import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/account.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/rentals/domain/notification_service.dart';
import 'package:sruu/features/rentals/domain/rental.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';

import '../_support/sruu_test_harness.dart';

Rental _rental() => Rental(
  id: 'r-n',
  listingId: 'l',
  listingTitle: 'Artículo',
  renterId: 'u-r',
  renterName: 'R',
  ownerId: 'u-o',
  ownerName: 'O',
  period: RentalPeriod.day,
  startDate: DateTime(2026),
  endDate: DateTime(2026, 1, 2),
  amount: 10,
  status: RentalStatus.approved,
);

/// HU-41 · Centro de notificaciones.
void main() {
  group('HU-41 Centro de notificaciones', () {
    group('Unitarias', () {
      test(
        'registra cada tipo de aviso de renta con su renta asociada',
        () async {
          final store = NotificationEventStore();
          final service = RecordingNotificationService(store);
          final rental = _rental();
          await service.notifyStatus(
            rental: rental,
            message: 'ok',
            type: NotificationType.approved,
          );
          await service.notifyPayment(rental: rental);
          await service.notifyReturn(rental: rental, lateFee: 0);
          await service.notifyCredit(rental: rental, amount: 5);

          final records = store.forUser('u-r');
          expect(records.map((r) => r.type).toSet(), {
            NotificationType.approved,
            NotificationType.payment,
            NotificationType.returned,
            NotificationType.credit,
          });
          expect(records.every((r) => r.targetId == 'r-n'), isTrue);
        },
      );

      test('marcar como leído cambia solo ese aviso', () {
        final store = NotificationEventStore();
        for (var i = 0; i < 2; i++) {
          store.add(
            NotificationRecord(
              id: 'n$i',
              userId: 'u',
              title: 't',
              message: 'm',
              type: NotificationType.rental,
              targetId: 'r',
              createdAt: DateTime(2026),
            ),
          );
        }
        store.markRead('n0');
        expect(store.forUser('u').where((r) => !r.isRead), hasLength(1));
      });
    });

    group('Integración', () {
      test('contador de no leídas y marcar todo como leído', () async {
        final container = appContainer();
        await signIn(container);
        await container.read(notificationsProvider.future);
        expect(container.read(unreadNotificationsCountProvider), 1);

        await container.read(markAllNotificationsReadProvider)();
        await container.read(notificationsProvider.future);

        expect(container.read(unreadNotificationsCountProvider), 0);
      });

      test('historial ordenado del más reciente al más antiguo', () async {
        final container = appContainer();
        await signIn(container);
        final items = await container.read(notificationsProvider.future);
        for (var i = 1; i < items.length; i++) {
          expect(items[i - 1].createdAt.isBefore(items[i].createdAt), isFalse);
        }
      });

      testWidgets('tocar un aviso lo marca leído y abre su renta', (
        tester,
      ) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester);
        await settle(tester);

        await tester.tap(find.byTooltip('Avisos'));
        await settle(tester);
        expect(find.text('Solicitud pendiente'), findsOneWidget);
        expect(find.text('Sin leer'), findsOneWidget);

        await tester.tap(find.text('Solicitud pendiente'));
        await settle(tester);
        expect(find.text('Detalle de renta'), findsOneWidget);

        await tester.pageBack();
        await settle(tester);
        expect(find.text('Sin leer'), findsNothing);
      });
    });
  });
}
