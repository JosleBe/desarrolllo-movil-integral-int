import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/data/mock_audit_repository.dart';
import 'package:sruu/features/admin/data/mock_incidence_repository.dart';
import 'package:sruu/features/admin/domain/admin_repositories.dart';
import 'package:sruu/features/admin/domain/incidence.dart';
import 'package:sruu/features/admin/presentation/incidence_form_page.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/notification_service.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-22 · Reportar una incidencia (RF-16).
void main() {
  group('HU-22 Reportar una incidencia', () {
    group('Unitarias', () {
      test('existen los cuatro tipos de incidencia', () {
        expect(IncidenceType.values.map((t) => t.label), [
          'Daño',
          'Demora',
          'Artículo faltante',
          'No entregado',
        ]);
      });

      test(
        'al registrarla la renta pasa a INCIDENCIA y avisa a ambos',
        () async {
          final store = NotificationEventStore();
          final rentals = MockRentalRepository(
            notificationService: RecordingNotificationService(store),
          );
          final incidences = MockIncidenceRepository(
            rentals,
            MockAuditRepository(),
          );

          final incidence = await incidences.report(
            const IncidenceDraft(
              rentalId: 'r-0',
              rentalTitle: 'Calculadora',
              type: IncidenceType.damage,
              description: '  Pantalla rota  ',
              reportedBy: 'Recepción',
            ),
          );

          expect(incidence.status, IncidenceStatus.open);
          expect(incidence.description, 'Pantalla rota');
          expect(
            (await rentals.findById('r-0'))!.status,
            RentalStatus.incident,
          );
          final notified = store.records.map((r) => r.userId).toSet();
          expect(notified, containsAll(['u-carlos', 'u-demo']));
        },
      );
    });

    group('Integración', () {
      test(
        'el reporte llega a la cola del Administrador y a los avisos',
        () async {
          final container = appContainer();
          await signIn(container);

          await container
              .read(adminActionsProvider)
              .reportIncidence(
                const IncidenceDraft(
                  rentalId: 'r-0',
                  rentalTitle: 'Calculadora científica Casio fx-991',
                  type: IncidenceType.delay,
                  description: 'No se devolvió a tiempo',
                  reportedBy: 'Usuario Demo',
                ),
              );

          final list = await container.read(incidencesProvider.future);
          expect(list.single.type, IncidenceType.delay);
          final rental = await container.read(
            rentalDetailProvider('r-0').future,
          );
          expect(rental!.status, RentalStatus.incident);
          final notices = await container.read(notificationsProvider.future);
          expect(notices.any((n) => n.title == 'Incidencia reportada'), isTrue);
        },
      );

      testWidgets('el formulario exige descripción y registra el reporte', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: IncidenceFormPage(
                rentalId: 'r-0',
                rentalTitle: 'Calculadora científica Casio fx-991',
              ),
            ),
          ),
        );
        await settle(tester);

        await tester.tap(find.widgetWithText(FilledButton, 'Reportar'));
        await settle(tester);
        expect(container.read(incidencesProvider).value ?? const [], isEmpty);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Descripción'),
          'Le falta la tapa',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Reportar'));
        await settle(tester);

        final saved = await tester.runAsync(
          () => container.read(incidenceRepositoryProvider).listAll(),
        );
        expect(saved!.single.description, 'Le falta la tapa');
        expect(saved.single.type, IncidenceType.damage);
      });
    });
  });
}
