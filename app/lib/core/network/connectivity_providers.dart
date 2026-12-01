import 'dart:async';
import 'dart:io' show Platform;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Flujo de cambios de conectividad. Se puede sustituir en pruebas.
final connectivityStreamProvider = Provider<Stream<List<ConnectivityResult>>>((
  ref,
) {
  // En pruebas no hay canal de plataforma: sin flujo de red.
  if (!kIsWeb && Platform.environment['FLUTTER_TEST'] == 'true') {
    return const Stream<List<ConnectivityResult>>.empty();
  }
  try {
    return Connectivity().onConnectivityChanged.handleError((Object _) {});
  } catch (_) {
    return const Stream<List<ConnectivityResult>>.empty();
  }
});

/// Se incrementa cada vez que la app recupera la conexión (HU-50).
///
/// Los proveedores de datos lo observan para volver a consultar solos.
final reconnectTickProvider = NotifierProvider<ReconnectTick, int>(
  ReconnectTick.new,
);

class ReconnectTick extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

/// `true` mientras haya conexión. Al volver de offline a online dispara el
/// reintento automático de las consultas (HU-50).
final isOnlineProvider = NotifierProvider<OnlineController, bool>(
  OnlineController.new,
);

class OnlineController extends Notifier<bool> {
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  @override
  bool build() {
    final stream = ref.watch(connectivityStreamProvider);
    _subscription = stream.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      final wasOffline = !state;
      state = online;
      if (online && wasOffline) {
        ref.read(reconnectTickProvider.notifier).bump();
      }
    }, onError: (Object _) {});
    ref.onDispose(() => _subscription?.cancel());
    return true;
  }
}
