import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/core/widgets/async_state_view.dart';
import 'package:sruu/core/widgets/skeleton_list.dart';

Widget buildView(
  Widget view, {
  Stream<List<ConnectivityResult>>? connectivity,
}) {
  final child = MaterialApp(home: Scaffold(body: view));
  if (connectivity == null) return ProviderScope(child: child);
  return ProviderScope(
    overrides: [
      connectivityResultsProvider.overrideWith((ref) => connectivity),
    ],
    child: child,
  );
}

void main() {
  testWidgets('muestra esqueletos durante la carga', (tester) async {
    await tester.pumpWidget(
      buildView(
        AsyncStateView<List<String>>(
          value: const AsyncValue.loading(),
          onRetry: () {},
          skeletonItemCount: 2,
          builder: (context, data) => Text(data.join(',')),
        ),
      ),
    );

    expect(find.byType(SkeletonList), findsOneWidget);
  });

  testWidgets('muestra estado vacío y oculta el constructor', (tester) async {
    await tester.pumpWidget(
      buildView(
        AsyncStateView<List<String>>(
          value: const AsyncValue.data(<String>[]),
          onRetry: () {},
          emptyMessage: 'No hay elementos',
          builder: (context, data) => Text('Datos: ${data.length}'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No hay elementos'), findsOneWidget);
    expect(find.text('Datos: 0'), findsNothing);
  });

  testWidgets('muestra error sin conexión y permite reintentar', (
    tester,
  ) async {
    var retries = 0;

    await tester.pumpWidget(
      buildView(
        AsyncStateView<List<String>>(
          value: AsyncValue.error('falló', StackTrace.current),
          onRetry: () => retries++,
          errorMessage: 'No pudimos cargar la información',
          builder: (context, data) => const Text('Datos'),
        ),
        connectivity: Stream.value(const <ConnectivityResult>[
          ConnectivityResult.none,
        ]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sin conexión a internet'), findsOneWidget);
    expect(find.text('No pudimos cargar la información'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    expect(retries, 1);
  });
}
