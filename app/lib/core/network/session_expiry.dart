import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Incrementa cuando el backend responde 401 para que la sesión local se
/// limpie y el router regrese al login (HU-50).
final sessionExpiryProvider = NotifierProvider<SessionExpiryController, int>(
  SessionExpiryController.new,
);

class SessionExpiryController extends Notifier<int> {
  @override
  int build() => 0;

  void expire() => state = state + 1;
}
