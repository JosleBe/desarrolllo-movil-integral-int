import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sruu/features/reception/presentation/qr_camera_page.dart';

void main() {
  Future<SharedPreferences> noPreferences() => Future<SharedPreferences>.delayed(
        Duration.zero,
        () => throw StateError('sin plugin'),
      );

  testWidgets('explica antes de pedir permiso y ofrece abrir ajustes', (
    tester,
  ) async {
    var requests = 0;
    var opens = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: QrCameraPage(
          statusReader: () async => PermissionStatus.denied,
          permissionRequester: () async {
            requests++;
            return PermissionStatus.denied;
          },
          appSettingsOpener: () async {
            opens++;
            return true;
          },
          connectivityReader: () async => [ConnectivityResult.wifi],
          preferences: noPreferences(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('La cámara se usa únicamente'), findsOneWidget);
    expect(requests, 0);

    await tester.tap(find.widgetWithText(FilledButton, 'Entendido, activar cámara'));
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(find.widgetWithText(FilledButton, 'Abrir ajustes'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Abrir ajustes'));
    await tester.pumpAndSettle();
    expect(opens, 1);
    expect(requests, 2);
  });

  testWidgets('escanea y devuelve el código con Navigator.pop', (tester) async {
    String? result;
    const code = 'SRUU|QR-1|pickup|firma';

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              result = await Navigator.push<String>(
                context,
                MaterialPageRoute<String>(
                  builder: (_) => QrCameraPage(
                    statusReader: () async => PermissionStatus.granted,
                    permissionRequester: () async => PermissionStatus.granted,
                    connectivityReader: () async => [ConnectivityResult.none],
                    preferences: noPreferences(),
                    scannerBuilder: (onCode) => ElevatedButton(
                      onPressed: () => onCode(code),
                      child: const Text('Detectar QR'),
                    ),
                  ),
                ),
              );
            },
            child: const Text('Abrir cámara'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir cámara'));
    await tester.pumpAndSettle();
    expect(find.byType(QrCameraPage), findsOneWidget);
    expect(
      find.text('Sin conexión: el escaneo funciona localmente.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Detectar QR'));
    await tester.pumpAndSettle();
    expect(result, code);
    expect(find.byType(QrCameraPage), findsNothing);
  });
}
