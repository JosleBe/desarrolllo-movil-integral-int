import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/reception/presentation/scan_page.dart';

/// Códigos de `PermissionStatus` en el canal de permission_handler.
const _denied = 0;
const _granted = 1;
const _permanentlyDenied = 4;
const _channel = MethodChannel('flutter.baseflow.com/permissions/methods');

/// HU-51 · Permisos de cámara para el QR (complementa HU-18).
void main() {
  late int statusOnCheck;
  late int statusOnRequest;
  late List<String> calls;

  setUp(() {
    calls = [];
    statusOnCheck = _denied;
    statusOnRequest = _denied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call.method);
          return switch (call.method) {
            'checkPermissionStatus' => statusOnCheck,
            'requestPermissions' => {
              for (final p in (call.arguments as List).cast<int>())
                p: statusOnRequest,
            },
            'openAppSettings' => true,
            _ => null,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  // Simula un teléfono Android; se restablece en [unmount].
  Future<void> pumpScan(WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: ScanPage(standalone: true))),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  }

  group('HU-51 Permisos de cámara para el QR', () {
    testWidgets('explica por qué usa la cámara antes de pedir el permiso', (
      tester,
    ) async {
      await pumpScan(tester);

      expect(
        find.text('Usaremos la cámara solo para leer el QR'),
        findsOneWidget,
      );
      expect(find.text('Permitir cámara'), findsOneWidget);
      expect(calls, isNot(contains('requestPermissions')));
      await unmount(tester);
    });

    testWidgets(
      'denegado: ofrece reintentar, abrir ajustes y el ingreso manual',
      (tester) async {
        await pumpScan(tester);
        await tester.tap(find.text('Permitir cámara'));
        await tester.pump();
        await tester.pump();

        expect(calls, contains('requestPermissions'));
        expect(find.text('Sin permiso de cámara'), findsOneWidget);
        expect(find.text('Abrir ajustes'), findsOneWidget);
        expect(find.text('Validar QR'), findsOneWidget);
        await unmount(tester);
      },
    );

    testWidgets('bloqueado: lleva a los ajustes del sistema', (tester) async {
      statusOnCheck = _permanentlyDenied;
      await pumpScan(tester);

      expect(find.text('El permiso de cámara está bloqueado'), findsOneWidget);
      await tester.tap(find.text('Abrir ajustes'));
      await tester.pump();
      expect(calls, contains('openAppSettings'));

      // Al regresar de ajustes con el permiso aún bloqueado, se mantiene.
      await tester.tap(find.text('Ya lo activé'));
      await tester.pump();
      await tester.pump();
      expect(find.text('El permiso de cámara está bloqueado'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('concedido al pedirlo: deja de mostrar la explicación', (
      tester,
    ) async {
      statusOnRequest = _granted;
      await pumpScan(tester);
      await tester.tap(find.text('Permitir cámara'));
      await tester.pump();
      await tester.pump();

      expect(
        find.text('Usaremos la cámara solo para leer el QR'),
        findsNothing,
      );
      expect(find.text('Sin permiso de cámara'), findsNothing);
      await unmount(tester);
    });
  });
}
