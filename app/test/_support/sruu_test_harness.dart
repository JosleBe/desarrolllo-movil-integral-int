// Utilidades compartidas por las pruebas de aceptación de las HU.
//
// Cada módulo de `test/modulo_XX_*` combina dos niveles:
// - Unitarias: dominio y repositorios en memoria, sin Riverpod ni widgets.
// - Integración: la app real (providers, acciones y pantallas) conectada
//   entre módulos a través de un [ProviderContainer] o de un `WidgetTester`.
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/app.dart';
import 'package:sruu/core/storage/token_storage.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/auth/data/mock_auth_repository.dart';
import 'package:sruu/features/auth/domain/auth_repository.dart';
import 'package:sruu/features/auth/domain/user.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/domain/listing_repository.dart';
import 'package:sruu/features/rentals/domain/rental.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';

/// Cuentas sembradas en el mock de autenticación.
abstract final class Cuentas {
  static const demo = ('demo@utez.edu.mx', 'demo1234'); // todos los roles
  static const laura = ('laura@utez.edu.mx', 'laura1234'); // rentador+vendedor
  static const pedro = ('pedro@utez.edu.mx', 'pedro1234'); // solo vendedor
}

/// Almacenamiento seguro en memoria, limpio para cada prueba.
TokenStorage freshTokenStorage() {
  FlutterSecureStorage.setMockInitialValues(<String, String>{});
  return TokenStorage(const FlutterSecureStorage());
}

/// Repositorio de autenticación en memoria con almacenamiento limpio.
MockAuthRepository freshAuthRepository() =>
    MockAuthRepository(freshTokenStorage());

/// Contenedor de la app con todos los repositorios reales en memoria.
///
/// Se libera solo al terminar la prueba.
ProviderContainer appContainer({MockAuthRepository? auth}) {
  final repository = auth ?? freshAuthRepository();
  final container = ProviderContainer(
    overrides: [authRepositoryProvider.overrideWithValue(repository)],
  );
  addTearDown(container.dispose);
  return container;
}

/// Espera a que el controlador resuelva la sesión inicial.
Future<void> settleSession(ProviderContainer container) async {
  container.read(authControllerProvider);
  for (var i = 0; i < 50; i++) {
    if (!container.read(authControllerProvider).isLoading) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// Inicia sesión con una cuenta sembrada y devuelve el usuario.
Future<User> signIn(
  ProviderContainer container, [
  (String, String) cuenta = Cuentas.demo,
]) async {
  await settleSession(container);
  final ok = await container
      .read(authControllerProvider.notifier)
      .login(email: cuenta.$1, password: cuenta.$2);
  expect(
    ok,
    isTrue,
    reason: container.read(authControllerProvider).errorMessage,
  );
  return container.read(authControllerProvider).user!;
}

/// Cierra la sesión actual y entra con otra cuenta.
Future<User> switchTo(
  ProviderContainer container,
  (String, String) cuenta,
) async {
  await container.read(authControllerProvider.notifier).logout();
  return signIn(container, cuenta);
}

/// Registra, verifica y deja lista una cuenta nueva. Si se piden permisos,
/// los activa como lo haría el Administrador (HU-25).
Future<(String, String)> registerVerified(
  AuthRepository auth, {
  required String email,
  String password = 'clave-segura-1',
  String fullName = 'Alumno de Prueba',
  bool renter = false,
  bool seller = false,
}) async {
  final result = await auth.register(
    fullName: fullName,
    email: email,
    password: password,
  );
  await auth.verifyEmail(email: email, token: result.devToken);
  if (renter) {
    await auth.setPermission(
      userId: result.user.id,
      permission: ManagedPermission.renter,
      active: true,
    );
  }
  if (seller) {
    await auth.setPermission(
      userId: result.user.id,
      permission: ManagedPermission.seller,
      active: true,
    );
  }
  return (email, password);
}

/// Borrador válido de publicación (HU-06, HU-08).
ListingDraft draftListing({
  String title = 'Kit de laboratorio de química',
  Category category = Category.other,
  List<PriceOption> prices = const [
    PriceOption(period: RentalPeriod.day, amount: 30),
    PriceOption(period: RentalPeriod.week, amount: 150),
  ],
  List<String> imageUrls = const [],
  double lateFeePerDay = 20,
}) {
  return ListingDraft(
    title: title,
    description: 'Material completo y en buen estado para prácticas.',
    category: category,
    condition: ItemCondition.good,
    prices: prices,
    imageUrls: imageUrls,
    lateFeePerDay: lateFeePerDay,
  );
}

/// Solicitud de renta de [days] días que empieza en [startIn].
RentalRequest rentalRequest(
  String listingId, {
  Duration startIn = const Duration(days: 1),
  int days = 2,
  String? ownerId,
  String? ownerName,
  String? title,
  double? unitPrice,
  double lateFeePerDay = 25,
}) {
  final start = DateTime.now().add(startIn);
  return RentalRequest(
    listingId: listingId,
    period: RentalPeriod.day,
    startDate: start,
    endDate: start.add(Duration(days: days)),
    ownerId: ownerId,
    ownerName: ownerName,
    listingTitle: title,
    unitPrice: unitPrice,
    lateFeePerDay: lateFeePerDay,
  );
}

/// Lleva una renta del repositorio hasta CONFIRMADA (aprobada y pagada).
Future<Rental> confirmedRental(
  RentalRepository repo, {
  String listingId = 'l-prueba',
  String renterId = 'u-renter',
  String ownerId = 'u-owner',
  Duration startIn = const Duration(days: 1),
  int days = 2,
}) async {
  final requested = await repo.request(
    renterId: renterId,
    renterName: 'Rentador',
    request: rentalRequest(
      listingId,
      startIn: startIn,
      days: days,
      ownerId: ownerId,
      ownerName: 'Vendedor',
      title: 'Artículo de prueba',
    ),
  );
  await repo.approve(rentalId: requested.id);
  return repo.pay(rentalId: requested.id);
}

/// Flujo con la app real: el Vendedor [sellerId] aprueba una solicitud.
Future<Rental> approveAs(
  ProviderContainer container,
  (String, String) seller,
  String rentalId,
) async {
  await switchTo(container, seller);
  return container.read(rentalActionsProvider).approve(rentalId);
}

/// Lee la bitácora completa sin filtros.
Future<int> auditCount(ProviderContainer container) async {
  final entries = await container.read(auditEntriesProvider.future);
  return entries.length;
}

/// Monta la app completa y deja la pantalla de login lista.
Future<void> pumpSruuApp(WidgetTester tester) async {
  FlutterSecureStorage.setMockInitialValues(<String, String>{});
  await tester.pumpWidget(const ProviderScope(child: SruuApp()));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

/// Inicia sesión desde la pantalla de login de la app.
Future<void> loginThroughUi(
  WidgetTester tester, [
  (String, String) cuenta = Cuentas.demo,
]) async {
  await tester.enterText(find.byType(TextFormField).first, cuenta.$1);
  await tester.enterText(find.byType(TextFormField).last, cuenta.$2);
  await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

/// Avanza el reloj de la prueba hasta que se asienten las animaciones y
/// los retrasos simulados de red (los repositorios en memoria esperan con
/// `Future.delayed`, que no agenda cuadros: por eso se bombea tiempo antes).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

/// Ejecuta [body] simulando una plataforma sin cámara (escritorio), para
/// que la pantalla de escaneo use el ingreso manual del QR.
Future<void> withoutCamera(Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}
