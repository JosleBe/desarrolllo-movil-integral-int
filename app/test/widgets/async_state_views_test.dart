import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/core/widgets/async_state_views.dart';
import 'package:sruu/core/widgets/skeleton.dart';

void main() {
  testWidgets('HU-50 muestra carga, error y vacío con el mismo estilo', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AsyncContentView<int>(
            value: AsyncLoading<int>(),
            builder: _never,
          ),
        ),
      ),
    );
    // HU-50: skeleton mientras carga.
    expect(find.byType(SkeletonList), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AsyncContentView<int>(
            value: const AsyncError<int>('fallo', StackTrace.empty),
            onRetry: () {},
            builder: _never,
          ),
        ),
      ),
    );
    expect(
      find.text('No pudimos cargar la información. Intenta de nuevo.'),
      findsOneWidget,
    );
    expect(find.text('Reintentar'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AsyncContentView<int>(
            value: AsyncData<int>(0),
            isEmpty: _isEmpty,
            emptyMessage: 'Sin resultados',
            builder: _never,
          ),
        ),
      ),
    );
    expect(find.text('Sin resultados'), findsOneWidget);
  });
}

Widget _never(int data) => Text('$data');

bool _isEmpty(int data) => data == 0;
