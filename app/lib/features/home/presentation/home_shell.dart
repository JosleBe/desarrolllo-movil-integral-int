import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../auth/presentation/providers/account_providers.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../../catalog/presentation/catalog_page.dart';
import '../../rentals/presentation/my_bookings_page.dart';
import 'hub_pages.dart';

/// Pantalla principal tras iniciar sesión.
///
/// Muestra navegación condicional según los permisos de la cuenta (HU-05):
/// - Catálogo: siempre visible (Usuario Base).
/// - Pedidos: solo con permiso Rentador.
/// - Vender (publicaciones y rentas de sus artículos): solo Vendedor.
/// - Gestión: Recepción y/o Administrador.
/// El perfil restringido (sin permisos) navega el catálogo e historial.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    final isSeller = user?.permissions.seller ?? false;
    final isRenter = user?.permissions.renter ?? false;
    final isAdmin = user?.permissions.admin ?? false;
    final unread = ref.watch(unreadNotificationsCountProvider);

    final isReception = user?.permissions.reception ?? false;

    // Secciones visibles según permisos (HU-05). Como máximo cuatro para
    // que la barra inferior sea legible en pantallas angostas.
    final destinations = <_Section>[
      const _Section(
        label: 'Catálogo',
        shortLabel: 'Catálogo',
        icon: Icons.explore_outlined,
        selectedIcon: Icons.explore,
        page: CatalogPage(),
      ),
      if (isRenter)
        const _Section(
          label: 'Mis pedidos',
          shortLabel: 'Pedidos',
          icon: Icons.shopping_bag_outlined,
          selectedIcon: Icons.shopping_bag,
          page: MyBookingsPage(),
        ),
      if (isSeller)
        const _Section(
          label: 'Vender',
          shortLabel: 'Vender',
          icon: Icons.sell_outlined,
          selectedIcon: Icons.sell,
          page: SellerHubPage(),
        ),
      if (isReception || isAdmin)
        _Section(
          label: isAdmin && !isReception
              ? 'Administración'
              : (isReception && !isAdmin ? 'Recepción' : 'Gestión'),
          shortLabel: isAdmin && !isReception
              ? 'Admin'
              : (isReception && !isAdmin ? 'Recepción' : 'Gestión'),
          icon: Icons.admin_panel_settings_outlined,
          selectedIcon: Icons.admin_panel_settings,
          page: ManagementHubPage(reception: isReception, admin: isAdmin),
        ),
    ];
    // Evita índice fuera de rango si cambian los permisos.
    final safeIndex = _index.clamp(0, destinations.length - 1);

    final scheme = Theme.of(context).colorScheme;
    final firstName = (user?.fullName ?? '').trim().split(' ').first;
    final initial = firstName.isEmpty ? '?' : firstName[0].toUpperCase();
    final onCatalog = safeIndex == 0;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: onCatalog ? 72 : null,
        titleSpacing: 20,
        title: onCatalog
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    firstName.isEmpty ? 'Hola' : 'Hola, $firstName',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    '¿Qué útil necesitas hoy?',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              )
            : Text(destinations[safeIndex].label),
        actions: [
          if (isRenter || isSeller)
            IconButton(
              tooltip: 'Mensajes',
              icon: const Icon(Icons.chat_bubble_outline_rounded),
              onPressed: () => context.push(AppRoutes.chats),
            ),
          IconButton(
            tooltip: 'Avisos',
            icon: Badge(
              isLabelVisible: unread > 0,
              backgroundColor: scheme.tertiary,
              label: Text(unread > 9 ? '9+' : '$unread'),
              child: const Icon(Icons.notifications_none_rounded),
            ),
            onPressed: () => context.push(AppRoutes.notifications),
          ),
          IconButton(
            tooltip: 'Mi perfil',
            icon: CircleAvatar(
              radius: 15,
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              child: Text(
                initial,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            onPressed: () => context.push(AppRoutes.profile),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: destinations[safeIndex].page,
      bottomNavigationBar: destinations.length > 1
          ? DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: NavigationBar(
                selectedIndex: safeIndex,
                onDestinationSelected: (i) => setState(() => _index = i),
                // Con muchas secciones, muestra la etiqueta solo en la
                // seleccionada para que no se encimen en pantallas angostas.
                labelBehavior: destinations.length > 4
                    ? NavigationDestinationLabelBehavior.onlyShowSelected
                    : NavigationDestinationLabelBehavior.alwaysShow,
                destinations: destinations
                    .map(
                      (s) => NavigationDestination(
                        icon: Icon(s.icon),
                        selectedIcon: Icon(s.selectedIcon),
                        label: s.shortLabel,
                        tooltip: s.label,
                      ),
                    )
                    .toList(),
              ),
            )
          : null,
    );
  }
}

class _Section {
  const _Section({
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.selectedIcon,
    required this.page,
  });

  final String label;

  /// Etiqueta corta para la barra de navegación (evita que se encimen).
  final String shortLabel;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
}
