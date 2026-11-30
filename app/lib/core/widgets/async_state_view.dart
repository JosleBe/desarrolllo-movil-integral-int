import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'empty_state_view.dart';
import 'error_state_view.dart';
import 'skeleton_list.dart';

final connectivityResultsProvider = StreamProvider<List<ConnectivityResult>>((
  ref,
) async* {
  final connectivity = Connectivity();
  try {
    yield await connectivity.checkConnectivity();
    yield* connectivity.onConnectivityChanged;
  } on Object {
    yield const <ConnectivityResult>[ConnectivityResult.wifi];
  }
});

class AsyncStateView<T> extends ConsumerWidget {
  const AsyncStateView({
    required this.value,
    required this.builder,
    required this.onRetry,
    this.isEmpty,
    this.emptyMessage = 'No hay información para mostrar.',
    this.errorMessage = 'No pudimos cargar la información. Intenta de nuevo.',
    this.skeletonItemCount = 4,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(BuildContext context, T data) builder;
  final VoidCallback onRetry;
  final bool Function(T data)? isEmpty;
  final String emptyMessage;
  final String errorMessage;
  final int skeletonItemCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return value.when(
      loading: () => SkeletonList(itemCount: skeletonItemCount),
      error: (_, _) {
        final connection = ref.watch(connectivityResultsProvider).value;
        final offline =
            connection != null &&
            (connection.isEmpty ||
                connection.every(
                  (result) => result == ConnectivityResult.none,
                ));
        return ErrorStateView(
          message: errorMessage,
          offline: offline,
          onRetry: onRetry,
        );
      },
      data: (data) {
        if (_empty(data)) {
          return EmptyStateView(message: emptyMessage);
        }
        return builder(context, data);
      },
    );
  }

  bool _empty(T data) {
    final predicate = isEmpty;
    if (predicate != null) return predicate(data);
    if (data is Iterable) return data.isEmpty;
    if (data is Map) return data.isEmpty;
    return false;
  }
}
