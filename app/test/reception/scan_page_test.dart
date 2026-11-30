import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/reception/presentation/scan_page.dart';

void main() {
  testWidgets('HU-51 sin camara mantiene el ingreso manual disponible', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: ScanPage())),
      );
      await tester.pump();

      expect(find.byIcon(Icons.no_photography_outlined), findsOneWidget);
      expect(find.text('Validar QR'), findsOneWidget);
      expect(find.text('Usar un QR de ejemplo'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
