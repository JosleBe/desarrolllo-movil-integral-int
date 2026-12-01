import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/account.dart';
import '../../features/auth/presentation/providers/account_providers.dart';
import '../../features/auth/presentation/providers/auth_controller.dart';
import '../../features/catalog/presentation/providers/catalog_providers.dart';
import '../network/connectivity_providers.dart';
import '../router/app_router.dart';

/// Intervalo de consulta periódica de avisos y disponibilidad (HU-11, HU-52).
final pollIntervalProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 30),
);

/// Comportamientos globales de la app, montados una sola vez sobre el router:
///
/// - Banner "Sin conexión" y reintento automático al volver la red (HU-50).
/// - Consulta de avisos y disponibilidad al abrir, al volver a primer plano
///   y cada cierto tiempo mientras se usa la app (HU-11, HU-52).
/// - Aviso emergente cuando llegan avisos nuevos (HU-52).
class AppRuntime extends ConsumerStatefulWidget {
  const AppRuntime({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppRuntime> createState() => _AppRuntimeState();
}

class _AppRuntimeState extends ConsumerState<AppRuntime>
    with WidgetsBindingObserver {
  Timer? _timer;
  String? _baselineUser;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(ref.read(pollIntervalProvider), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() {
    if (!mounted) return;
    if (ref.read(authControllerProvider).user == null) return;
    ref.invalidate(notificationsProvider);
    ref.invalidate(catalogResultsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(isOnlineProvider);

    // Solo avisa de llegadas nuevas, no de la primera carga tras el login.
    ref.listen<AsyncValue<List<AppNotification>>>(notificationsProvider, (
      previous,
      current,
    ) {
      if (current.isLoading || current.value == null) return;
      // La primera carga de cada sesión fija la base; no se anuncia.
      final uid = ref.read(authControllerProvider).user?.id;
      if (uid != _baselineUser) {
        _baselineUser = uid;
        return;
      }
      final before = previous?.value;
      final after = current.value!;
      if (before == null) return;
      final known = before.map((n) => n.id).toSet();
      final fresh = after.where((n) => !n.isRead && !known.contains(n.id));
      if (fresh.isEmpty) return;
      final next = after.where((n) => !n.isRead).length;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              next == 1
                  ? 'Tienes un aviso nuevo'
                  : 'Tienes $next avisos sin leer',
            ),
            action: SnackBarAction(
              label: 'Ver',
              onPressed: () =>
                  ref.read(routerProvider).push(AppRoutes.notifications),
            ),
          ),
        );
    });

    return Column(
      children: [
        Expanded(child: widget.child),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: online
              ? const SizedBox(width: double.infinity)
              : const _OfflineBanner(),
        ),
      ],
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.inverseSurface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.wifi_off_rounded, color: scheme.onInverseSurface),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Sin conexión. Reintentaremos automáticamente.',
                  style: TextStyle(
                    color: scheme.onInverseSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
