import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/app.dart';
import 'package:sruu/core/widgets/app_runtime.dart';
import 'package:sruu/features/auth/domain/account.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/reception/presentation/providers/reception_providers.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';

import '../_support/sruu_test_harness.dart';

/// HU-52 · Avisos dentro de la app.
void main() {
  group('HU-52 Avisos dentro de la app', () {
    group('Unitarias', () {
      test(
        'cada aviso guarda tipo, mensaje, estado y renta asociada',
        () async {
          final auth = freshAuthRepository();
          await auth.login(email: Cuentas.demo.$1, password: Cuentas.demo.$2);
          await auth.notifyUser(
            userId: 'u-demo',
            title: 'Pago confirmado',
            message: 'Tu pago fue confirmado.',
            type: NotificationType.payment,
            rentalId: 'r-2',
          );
          final notice = (await auth.listNotifications()).firstWhere(
            (n) => n.title == 'Pago confirmado',
          );
          expect(notice.type, NotificationType.payment);
          expect(notice.rentalId, 'r-2');
          expect(notice.isRead, isFalse);
        },
      );
    });

    group('Integración', () {
      test('aprobación, pago, devolución y saldo generan avisos', () async {
        final container = appContainer();
        await approveAs(container, Cuentas.laura, 'r-2');
        await switchTo(container, Cuentas.demo);
        final paid = await container.read(rentalActionsProvider).pay('r-2');
        final reception = container.read(receptionActionsProvider);
        await reception.receive(rentalId: paid.id, itemCondition: 'ok');
        await reception.deliver(
          rentalId: paid.id,
          scannedToken: paid.ticket!.token,
        );
        await container.read(rentalActionsProvider).registerReturn(paid.id);

        final types = (await container.read(
          notificationsProvider.future,
        )).where((n) => n.rentalId == 'r-2').map((n) => n.type).toSet();
        expect(
          types,
          containsAll([
            NotificationType.approved,
            NotificationType.payment,
            NotificationType.returned,
          ]),
        );
      });

      testWidgets(
        'insignia de no leídos y aviso emergente al llegar uno nuevo',
        (tester) async {
          FlutterSecureStorage.setMockInitialValues(<String, String>{});
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                pollIntervalProvider.overrideWithValue(
                  const Duration(seconds: 2),
                ),
              ],
              child: const SruuApp(),
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));
          await loginThroughUi(tester);
          await settle(tester);

          // Usuario Demo arranca con un aviso sin leer.
          final badge = find.descendant(
            of: find.byTooltip('Avisos'),
            matching: find.byType(Badge),
          );
          expect(tester.widget<Badge>(badge).isLabelVisible, isTrue);
          expect(
            find.descendant(of: badge, matching: find.text('1')),
            findsOneWidget,
          );

          final container = ProviderScope.containerOf(
            tester.element(find.byType(SruuApp)),
          );
          final me = container.read(authControllerProvider).user!;
          await tester.runAsync(
            () => container
                .read(accountRepositoryProvider)
                .notifyUser(
                  userId: me.id,
                  title: 'Solicitud aprobada',
                  message: 'Ya puedes pagar.',
                  type: NotificationType.approved,
                  rentalId: 'r-2',
                ),
          );

          // La consulta periódica descubre el aviso sin tocar nada.
          await tester.pump(const Duration(seconds: 2));
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pump(const Duration(milliseconds: 500));

          expect(find.text('Tienes 2 avisos sin leer'), findsOneWidget);
          expect(
            find.descendant(of: badge, matching: find.text('2')),
            findsOneWidget,
          );
          // Desmonta la app para detener la consulta periódica.
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 5));
        },
      );

      testWidgets('volver a primer plano también consulta avisos', (
        tester,
      ) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester);
        await settle(tester);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SruuApp)),
        );
        final me = container.read(authControllerProvider).user!;
        await tester.runAsync(
          () => container
              .read(accountRepositoryProvider)
              .notifyUser(
                userId: me.id,
                title: 'Saldo a favor',
                message: 'Se abonó tu saldo.',
                type: NotificationType.credit,
              ),
        );

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Tienes 2 avisos sin leer'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    });
  });
}
