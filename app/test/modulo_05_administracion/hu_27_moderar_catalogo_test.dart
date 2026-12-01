import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/admin/domain/admin_repositories.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/presentation/moderation_page.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/catalog/data/mock_listing_repository.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-27 · Moderar el catálogo (RNF-08).
void main() {
  group('HU-27 Moderar el catálogo', () {
    group('Unitarias', () {
      test('el Administrador pausa o retira cualquier publicación', () async {
        final repo = MockListingRepository();
        final paused = await repo.moderatePause(
          listingId: 'l-3',
          reason: 'Fotos engañosas',
        );
        expect(paused.status, ListingStatus.paused);

        await repo.moderateRemove(listingId: 'l-1', reason: 'Prohibido');
        expect(await repo.findById('l-1'), isNull);
      });
    });

    group('Integración', () {
      test('sin motivo no se modera', () async {
        final container = appContainer();
        await signIn(container);
        final listing = (await container.read(
          allListingsProvider.future,
        )).first;
        await expectLater(
          container
              .read(adminActionsProvider)
              .moderatePause(listing: listing, reason: ' '),
          throwsA(isA<ReasonRequired>()),
        );
      });

      test(
        'pausar con motivo: catálogo, bitácora y aviso al Vendedor',
        () async {
          final container = appContainer();
          await signIn(container);
          final listing = (await container.read(
            allListingsProvider.future,
          )).firstWhere((l) => l.ownerId == 'u-pedro');

          await container
              .read(adminActionsProvider)
              .moderatePause(listing: listing, reason: 'Contenido inapropiado');

          final catalog = await container.read(catalogResultsProvider.future);
          expect(catalog.map((l) => l.id), isNot(contains(listing.id)));
          final audit = await container
              .read(auditRepositoryProvider)
              .query(const AuditFilters(action: AuditAction.listingModerated));
          expect(audit.first.reason, 'Contenido inapropiado');

          await switchTo(container, Cuentas.pedro);
          final notices = await container.read(notificationsProvider.future);
          expect(
            notices.any((n) => n.message.contains('Contenido inapropiado')),
            isTrue,
          );
        },
      );

      test('retirar elimina la publicación y avisa con el motivo', () async {
        final container = appContainer();
        await signIn(container);
        final listing = (await container.read(
          allListingsProvider.future,
        )).firstWhere((l) => l.ownerId == 'u-laura');

        await container
            .read(adminActionsProvider)
            .moderateRemove(listing: listing, reason: 'Artículo prohibido');

        final all = await container.read(allListingsProvider.future);
        expect(all.map((l) => l.id), isNot(contains(listing.id)));
        await switchTo(container, Cuentas.laura);
        final notices = await container.read(notificationsProvider.future);
        expect(
          notices.any((n) => n.title == 'Tu publicación fue retirada'),
          isTrue,
        );
      });

      testWidgets('la pantalla pide el motivo para pausar', (tester) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: ModerationPage()),
          ),
        );
        await settle(tester);

        await tester.tap(find.text('Pausar').first);
        await settle(tester);
        expect(find.text('Motivo (obligatorio)'), findsOneWidget);
      });
    });
  });
}
