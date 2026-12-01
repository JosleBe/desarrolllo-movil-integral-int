import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/auth_repository.dart';
import 'package:sruu/features/auth/domain/user_permissions.dart';
import 'package:sruu/features/catalog/domain/listing_repository.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';
import 'package:sruu/features/catalog/presentation/providers/listing_actions.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-05 · Permisos independientes por cuenta (RF-04, matriz ABAC).
void main() {
  group('HU-05 Permisos independientes por cuenta', () {
    group('Unitarias (matriz de permisos)', () {
      test('solo Rentador: no es completo ni restringido', () {
        const p = UserPermissions(renter: true);
        expect(p.isFull, isFalse);
        expect(p.isRestricted, isFalse);
      });

      test('solo Vendedor: no es completo ni restringido', () {
        const p = UserPermissions(seller: true);
        expect(p.isFull, isFalse);
        expect(p.isRestricted, isFalse);
      });

      test('ambos activos: perfil completo', () {
        const p = UserPermissions(renter: true, seller: true);
        expect(p.isFull, isTrue);
      });

      test('ambos inactivos: perfil restringido aunque sea operativo', () {
        const p = UserPermissions(reception: true, admin: true);
        expect(p.isRestricted, isTrue);
      });

      test('cambiar un permiso no altera el otro', () async {
        final auth = freshAuthRepository();
        final users = await auth.listUsers();
        final laura = users.firstWhere((u) => u.email == Cuentas.laura.$1);

        final updated = await auth.setPermission(
          userId: laura.id,
          permission: ManagedPermission.renter,
          active: false,
        );

        expect(updated.permissions.renter, isFalse);
        expect(updated.permissions.seller, isTrue);
      });
    });

    group('Integración (acciones validan el permiso)', () {
      test('solo Vendedor puede publicar pero no rentar', () async {
        final container = appContainer();
        await signIn(container, Cuentas.pedro);

        final listing = await container
            .read(listingActionsProvider)
            .create(draftListing(title: 'Osciloscopio de Pedro'));
        expect(listing.ownerName, 'Pedro S.');

        final ajeno = (await container.read(
          catalogResultsProvider.future,
        )).firstWhere((l) => l.ownerId != listing.ownerId && l.isRentable);
        expect(
          container.read(rentalActionsProvider).denyReason(ajeno),
          contains('permiso de Rentador'),
        );
        await expectLater(
          container
              .read(rentalActionsProvider)
              .request(rentalRequest(ajeno.id), listing: ajeno),
          throwsA(isA<RentalNotAllowed>()),
        );
      });

      test('solo Rentador puede rentar pero no publicar', () async {
        final auth = freshAuthRepository();
        final cuenta = await registerVerified(
          auth,
          email: 'rentador@utez.edu.mx',
          renter: true,
        );
        final container = appContainer(auth: auth);
        await signIn(container, cuenta);

        await expectLater(
          container.read(listingActionsProvider).create(draftListing()),
          throwsA(isA<SellerPermissionRequired>()),
        );
        final ajeno = (await container.read(
          catalogResultsProvider.future,
        )).firstWhere((l) => l.isRentable);
        expect(container.read(rentalActionsProvider).denyReason(ajeno), isNull);
        final rental = await container
            .read(rentalActionsProvider)
            .request(
              rentalRequest(ajeno.id, startIn: const Duration(days: 40)),
              listing: ajeno,
            );
        expect(rental.renterId, isNot(ajeno.ownerId));
      });

      test('ambos activos: publica y renta', () async {
        final container = appContainer();
        await signIn(container, Cuentas.laura);

        await container.read(listingActionsProvider).create(draftListing());
        final ajeno = (await container.read(
          catalogResultsProvider.future,
        )).firstWhere((l) => l.ownerId != 'u-laura' && l.isRentable);
        expect(container.read(rentalActionsProvider).denyReason(ajeno), isNull);
      });

      test('ambos inactivos: solo navegación e historial', () async {
        final auth = freshAuthRepository();
        final cuenta = await registerVerified(
          auth,
          email: 'lector@utez.edu.mx',
        );
        final container = appContainer(auth: auth);
        await signIn(container, cuenta);

        final catalogo = await container.read(catalogResultsProvider.future);
        expect(catalogo, isNotEmpty, reason: 'puede navegar el catálogo');
        expect(await container.read(myRentalsProvider.future), isEmpty);
        await expectLater(
          container.read(listingActionsProvider).create(draftListing()),
          throwsA(isA<SellerPermissionRequired>()),
        );
        expect(
          container.read(rentalActionsProvider).denyReason(catalogo.first),
          isNotNull,
        );
      });
    });

    group('Integración (la interfaz muestra solo los módulos habilitados)', () {
      testWidgets('solo Vendedor ve "Vender" y no "Pedidos"', (tester) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester, Cuentas.pedro);
        await settle(tester);

        expect(find.text('Vender'), findsWidgets);
        expect(find.text('Pedidos'), findsNothing);
      });

      testWidgets('ambos permisos ven "Pedidos" y "Vender"', (tester) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester, Cuentas.laura);
        await settle(tester);

        expect(find.text('Pedidos'), findsWidgets);
        expect(find.text('Vender'), findsWidgets);
      });
    });
  });
}
