import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:sruu/features/admin/domain/admin_repositories.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/domain/incidence.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/admin/presentation/providers/dashboard_providers.dart';
import 'package:sruu/features/auth/domain/account.dart';
import 'package:sruu/features/auth/domain/auth_repository.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';
import 'package:sruu/features/catalog/presentation/providers/listing_actions.dart';
import 'package:sruu/features/chat/presentation/providers/chat_providers.dart';
import 'package:sruu/features/reception/domain/qr_validation.dart';
import 'package:sruu/features/reception/presentation/providers/reception_providers.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';
import 'package:sruu/features/reviews/presentation/providers/reputation_providers.dart';
import 'package:sruu/features/reviews/presentation/providers/review_providers.dart';

import '../_support/sruu_test_harness.dart';

/// Recorrido completo del sistema con la app real (todos los módulos
/// conectados): Vendedor nuevo y Rentador nuevo, Recepción y Administrador.
void main() {
  test('ciclo de vida completo de una renta, de registro a reseña', () async {
    final auth = freshAuthRepository();
    final container = appContainer(auth: auth);

    // --- Épica 1: registro y verificación de dos alumnos nuevos ----------
    final vendedora = await registerVerified(
      auth,
      email: 'vendedora@utez.edu.mx',
      fullName: 'Valeria Vendedora',
    );
    final rentador = await registerVerified(
      auth,
      email: 'rentador@utez.edu.mx',
      fullName: 'Rubén Rentador',
    );

    // --- HU-25: el Administrador activa sus permisos ---------------------
    await signIn(container);
    final users = await container.read(adminUsersProvider.future);
    final valeria = users.firstWhere((u) => u.email == vendedora.$1);
    final ruben = users.firstWhere((u) => u.email == rentador.$1);
    final admin = container.read(adminActionsProvider);
    await admin.reactivatePermission(
      user: valeria,
      permission: ManagedPermission.seller,
      reason: 'Alta de vendedora',
    );
    await admin.reactivatePermission(
      user: ruben,
      permission: ManagedPermission.renter,
      reason: 'Alta de rentador',
    );

    // --- Épica 2: la Vendedora publica (HU-06/08/09) ---------------------
    await switchTo(container, vendedora);
    final listing = await container
        .read(listingActionsProvider)
        .create(
          draftListing(
            title: 'Osciloscopio portátil',
            prices: const [PriceOption(period: RentalPeriod.day, amount: 60)],
            imageUrls: const ['mock://frente'],
            lateFeePerDay: 30,
          ),
        );

    // --- HU-10/11/13: el Rentador busca y solicita -----------------------
    await switchTo(container, rentador);
    container.read(catalogFiltersProvider.notifier).setQuery('osciloscopio');
    final found = await container.read(catalogResultsProvider.future);
    expect(found.single.id, listing.id);
    final requested = await container
        .read(rentalActionsProvider)
        .request(
          rentalRequest(
            listing.id,
            days: 2,
            ownerId: listing.ownerId,
            ownerName: listing.ownerName,
            title: listing.title,
            unitPrice: 60,
            lateFeePerDay: listing.lateFeePerDay,
          ),
          listing: listing,
        );
    expect(requested.status, RentalStatus.pendingApproval);
    expect(requested.amount, 120);

    // --- HU-42: coordinan por chat --------------------------------------
    final conversation = await container
        .read(chatActionsProvider)
        .open(requested);
    await container
        .read(chatActionsProvider)
        .send(conversation.id, '¿Lo dejas mañana en Recepción?');

    // --- HU-38: la Vendedora aprueba ------------------------------------
    await switchTo(container, vendedora);
    final inbox = await container.read(sellerRentalsProvider.future);
    expect(inbox.single.id, requested.id);
    await container.read(rentalActionsProvider).approve(requested.id);

    // --- HU-14/15: el Rentador paga y recibe su QR -----------------------
    await switchTo(container, rentador);
    final paid = await container.read(rentalActionsProvider).pay(requested.id);
    expect(paid.status, RentalStatus.confirmed);
    final pickupQr = paid.ticket!.payload;

    // --- Épica 4: Recepción recibe, valida y entrega ---------------------
    await switchTo(container, Cuentas.demo);
    final reception = container.read(receptionActionsProvider);
    await reception.receive(rentalId: paid.id, itemCondition: 'Completo');
    final scan = await reception.validateAny(pickupQr);
    expect(scan, isA<QrValid>());
    await reception.deliver(
      rentalId: paid.id,
      scannedToken: (scan as QrValid).token!,
    );
    expect(
      (await reception.validateAny(pickupQr) as QrRejected).reason,
      QrRejectionReason.alreadyUsed,
      reason: 'HU-17: el QR de entrega es de un solo uso',
    );

    // --- HU-21/39: devolución tardía con cargo y retorno -----------------
    final onRent = await container.read(rentalDetailProvider(paid.id).future);
    final returnQr = onRent!.returnTicket!.payload;
    expect(await reception.validateAny(returnQr), isA<QrValid>());
    final returned = await container
        .read(rentalActionsProvider)
        .registerReturn(
          paid.id,
          itemCondition: 'Sin daños',
          returnedAt: onRent.dueAt.add(const Duration(hours: 5)),
        );
    expect(returned.lateFee, 30);
    await reception.returnToSeller(rentalId: paid.id);
    final finished = await container.read(rentalDetailProvider(paid.id).future);
    expect(finished!.status, RentalStatus.finished);

    // --- HU-43/44/45: reseña, reputación y respuesta ---------------------
    await switchTo(container, rentador);
    final review = await container
        .read(reviewActionsProvider)
        .create(rental: finished, rating: 5, comment: 'Impecable');
    final notices = await container.read(notificationsProvider.future);
    expect(
      notices.map((n) => n.type),
      containsAll([
        NotificationType.approved,
        NotificationType.payment,
        NotificationType.returned,
        NotificationType.lateFee,
      ]),
      reason: 'HU-41/52: cada cambio de estado generó su aviso',
    );

    await switchTo(container, vendedora);
    await container
        .read(reviewActionsProvider)
        .reply(reviewId: review.id, reply: '¡Gracias!');
    final reputation = await container.read(
      userReputationProvider(listing.ownerId).future,
    );
    expect(reputation.average, 5);
    expect(reputation.completedRentals, 1);
    final earnings = await container.read(sellerEarningsProvider.future);
    expect(earnings.totalEarnings, 120);
    final chats = await container.read(chatConversationsProvider.future);
    expect(
      chats.single.status.name,
      'closed',
      reason: 'HU-42: el chat se cierra al finalizar la renta',
    );

    // --- Épica 5/11: el Administrador audita y mide ----------------------
    await switchTo(container, Cuentas.demo);
    final audit = await container
        .read(auditRepositoryProvider)
        .query(const AuditFilters(action: AuditAction.permissionReactivated));
    expect(
      audit.map((e) => e.reason),
      containsAll(['Alta de vendedora', 'Alta de rentador']),
    );
    final metrics = await container.read(dashboardMetricsProvider.future);
    expect(metrics.income, greaterThanOrEqualTo(120));
  });

  test('flujo de excepción: incidencia, resolución y sanción', () async {
    final container = appContainer();
    await signIn(container);

    // Recepción detecta un daño al devolver (HU-21 → HU-22).
    await container
        .read(adminActionsProvider)
        .reportIncidence(
          const IncidenceDraft(
            rentalId: 'r-0',
            rentalTitle: 'Calculadora científica Casio fx-991',
            type: IncidenceType.damage,
            description: 'Pantalla estrellada',
            reportedBy: 'Recepción',
          ),
        );
    final rental = await container.read(rentalDetailProvider('r-0').future);
    expect(rental!.status, RentalStatus.incident);

    // El Administrador resuelve (HU-23) y sanciona (HU-24) sin tocar el
    // otro permiso (RN-02).
    final incidence = (await container.read(incidencesProvider.future)).single;
    await container
        .read(adminActionsProvider)
        .resolveIncidence(
          incidenceId: incidence.id,
          resolution: 'El rentador cubre la reparación',
        );
    final laura = (await container.read(
      adminUsersProvider.future,
    )).firstWhere((u) => u.email == Cuentas.laura.$1);
    await container
        .read(adminActionsProvider)
        .suspendPermission(
          user: laura,
          permission: ManagedPermission.renter,
          reason: 'Daño reiterado',
        );

    final entries = await container
        .read(auditRepositoryProvider)
        .query(const AuditFilters());
    expect(
      entries.map((e) => e.action),
      containsAll([
        AuditAction.incidenceResolved,
        AuditAction.permissionSuspended,
      ]),
    );
    final updated = (await container.read(
      adminUsersProvider.future,
    )).firstWhere((u) => u.id == laura.id);
    expect(updated.permissions.renter, isFalse);
    expect(updated.permissions.seller, isTrue);
  });

  testWidgets('recorrido por la interfaz: solicitar, ver avisos y boleto', (
    tester,
  ) async {
    await pumpSruuApp(tester);
    await loginThroughUi(tester);
    await settle(tester);

    // Solicita el multímetro desde el catálogo.
    await tester.tap(find.text('Multímetro digital').first);
    await settle(tester);
    final solicitar = find.widgetWithText(FilledButton, 'Solicitar renta');
    await tester.scrollUntilVisible(solicitar, 200);
    await tester.tap(solicitar);
    await settle(tester);
    final enviar = find.widgetWithText(FilledButton, 'Solicitar');
    await tester.ensureVisible(enviar);
    await tester.tap(enviar);
    await settle(tester);
    await tester.pageBack();
    await settle(tester);

    // Aparece en "Pedidos".
    await tester.tap(find.text('Pedidos').last);
    await settle(tester);
    expect(find.text('Multímetro digital'), findsWidgets);

    // Abre el aviso pendiente y llega al detalle de la renta.
    await tester.tap(find.byTooltip('Avisos'));
    await settle(tester);
    await tester.tap(find.text('Solicitud pendiente'));
    await settle(tester);
    expect(find.text('Detalle de renta'), findsOneWidget);
    expect(
      find.byType(QrImageView),
      findsNothing,
      reason: 'sin pago aprobado aún no hay boleto',
    );
    expect(tester.takeException(), isNull);
  });
}
