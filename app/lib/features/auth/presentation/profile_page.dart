import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/app_theme_scope.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../catalog/presentation/my_listings_page.dart';
import '../../rentals/presentation/my_bookings_page.dart';
import '../../rentals/presentation/my_rentals_page.dart';
import '../../rentals/presentation/payment_history_page.dart';
import '../../rentals/presentation/seller_earnings_page.dart';
import '../../reports/domain/report.dart';
import '../../reports/presentation/report_page.dart';
import '../../reviews/domain/review.dart';
import '../../reviews/domain/review_repository.dart';
import '../../reviews/presentation/reviews_page.dart';
import '../data/vouch_repository.dart';
import '../domain/user.dart';
import '../domain/user_permissions.dart';
import 'providers/auth_controller.dart';

/// Gestión de perfil (HU-04).
///
/// Permite editar datos de contacto (nombre, teléfono) pero no el correo
/// institucional. Muestra los permisos de la cuenta y, si el perfil está
/// restringido (sin permisos activos), lo indica en modo solo lectura.
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider).user;
    _nameController = TextEditingController(text: user?.fullName ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref
        .read(authControllerProvider.notifier)
        .updateProfile(
          fullName: _nameController.text,
          phone: _phoneController.text,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok ? 'Perfil actualizado' : 'No se pudo actualizar el perfil',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final restricted = user.permissions.isRestricted;

    return AppThemeScope(
      child: Scaffold(
        appBar: AppBar(title: const Text('Mi perfil')),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (restricted) const _RestrictedBanner(),
                      _PermissionsCard(permissions: user.permissions),
                      const SizedBox(height: 16),
                      _ReputationCard(userId: user.id),
                      const SizedBox(height: 16),
                      _VouchCard(user: user),
                      const SizedBox(height: 16),
                      const _ThemeSelector(),
                      const SizedBox(height: 16),
                      _HistoryCard(permissions: user.permissions),
                      const SizedBox(height: 16),
                      _SecurityCard(userId: user.id),
                      const SizedBox(height: 16),
                      TextFormField(
                        initialValue: user.email,
                        readOnly: true,
                        enabled: false,
                        decoration: const InputDecoration(
                          labelText: 'Correo institucional',
                          helperText: 'El correo no se puede modificar',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        enabled: !_saving && !restricted,
                        decoration: const InputDecoration(
                          labelText: 'Nombre completo',
                        ),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Ingresa tu nombre'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        enabled: !_saving && !restricted,
                        decoration: const InputDecoration(
                          labelText: 'Teléfono de contacto',
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (!restricted)
                        FilledButton(
                          onPressed: _saving ? null : _save,
                          child: _saving
                              ? const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Guardar cambios'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RestrictedBanner extends StatelessWidget {
  const _RestrictedBanner();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.lock_outline, color: scheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Perfil restringido: solo lectura. No tienes permisos de '
                'Rentador ni Vendedor activos.',
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionsCard extends StatelessWidget {
  const _PermissionsCard({required this.permissions});

  final UserPermissions permissions;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Permisos de la cuenta',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _PermissionRow(label: 'Rentador', active: permissions.renter),
            _PermissionRow(label: 'Vendedor', active: permissions.seller),
          ],
        ),
      ),
    );
  }
}

/// Historial general del usuario (HU-04): accesos a sus rentas y
/// publicaciones con su estado. Se muestra siempre, incluso con permisos
/// inactivos, para permitir la consulta en modo solo lectura.
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.permissions});

  final UserPermissions permissions;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mi historial',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Consulta tus rentas y publicaciones con su estado actual.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.shopping_bag_outlined),
              title: const Text('Mis solicitudes de renta'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const MyBookingsPage()),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.move_to_inbox_outlined),
              title: const Text('Solicitudes recibidas'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const MyRentalsPage()),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('Historial de pagos y comprobantes'),
              subtitle: const Text('Descarga comprobantes en PDF'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PaymentHistoryPage(),
                ),
              ),
            ),
            if (permissions.seller)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.insights_outlined),
                title: const Text('Mis ganancias e ingresos'),
                subtitle: const Text('Métricas y rendimiento por artículo'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SellerEarningsPage(),
                  ),
                ),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('Mis publicaciones'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const MyListingsPage()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReputationCard extends ConsumerWidget {
  const _ReputationCard({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reputation = ref.watch(sellerReputationProvider(userId));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Reputación', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            AsyncStateView<Reputation>(
              value: reputation,
              onRetry: () => ref.invalidate(sellerReputationProvider(userId)),
              builder: (context, data) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.star, color: Colors.amber),
                      const SizedBox(width: 8),
                      Text(
                        data.ratingCount == 0
                            ? 'Sin calificaciones'
                            : 'Promedio ${data.average.toStringAsFixed(1)} '
                                  'de ${data.ratingCount} reseñas',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Rentas completadas: ${data.completedRentals}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.rate_review_outlined),
                    title: const Text('Mis reseñas'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ReviewsPage(sellerId: userId),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VouchCard extends ConsumerWidget {
  const _VouchCard({required this.user});

  final User user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(vouchStatusProvider(user.id));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Aval e insignias',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            AsyncStateView<VouchStatus>(
              value: status,
              onRetry: () => ref.invalidate(vouchStatusProvider(user.id)),
              builder: (context, value) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        value == VouchStatus.endorsed
                            ? Icons.verified_outlined
                            : Icons.hourglass_top_outlined,
                        color: value == VouchStatus.endorsed
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.outline,
                      ),
                      const SizedBox(width: 8),
                      Text('Estado: ${value.label}'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final badge in _badges(value))
                        Chip(
                          avatar: const Icon(Icons.badge_outlined, size: 16),
                          label: Text(badge),
                        ),
                    ],
                  ),
                  if (value == VouchStatus.none)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _request(context, ref),
                        icon: const Icon(Icons.verified_user_outlined),
                        label: const Text('Solicitar aval'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<String> _badges(VouchStatus status) {
    final badges = <String>[...user.badges];
    if (status == VouchStatus.endorsed && !badges.contains(status.label)) {
      badges.add(status.label);
    }
    return badges;
  }

  Future<void> _request(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(requestVouchProvider)(user.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Solicitud de aval enviada')),
        );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('No se pudo solicitar el aval')),
        );
    }
  }
}

class _ThemeSelector extends ConsumerWidget {
  const _ThemeSelector();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tema', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Elige claro, oscuro o según el sistema. Se guarda en este dispositivo.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            SegmentedButton<AppThemeMode>(
              segments: [
                for (final option in AppThemeMode.values)
                  ButtonSegment<AppThemeMode>(
                    value: option,
                    label: Text(option.shortLabel),
                    icon: Icon(switch (option) {
                      AppThemeMode.system => Icons.brightness_auto,
                      AppThemeMode.light => Icons.light_mode_outlined,
                      AppThemeMode.dark => Icons.dark_mode_outlined,
                    }),
                  ),
              ],
              selected: <AppThemeMode>{mode},
              onSelectionChanged: (selection) {
                if (selection.isEmpty) return;
                ref.read(setThemeModeProvider)(selection.first);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Seguridad y ciclo de vida de la cuenta (HU-29, HU-30, HU-31, HU-32).
class _SecurityCard extends StatelessWidget {
  const _SecurityCard({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Seguridad y cuenta',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const _SecurityTile(
              icon: Icons.lock_outline,
              label: 'Cambiar contraseña',
              route: AppRoutes.changePassword,
            ),
            const _SecurityTile(
              icon: Icons.devices_outlined,
              label: 'Sesiones activas',
              route: AppRoutes.sessions,
            ),
            const _SecurityTile(
              icon: Icons.favorite_outline,
              label: 'Mis favoritos',
              route: AppRoutes.favorites,
            ),
            const _SecurityTile(
              icon: Icons.notifications_none,
              label: 'Avisos',
              route: AppRoutes.notifications,
            ),
            const _SecurityTile(
              icon: Icons.build_outlined,
              label: 'Panel de modos y ambientes',
              route: AppRoutes.modosDemo,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Reportar usuario'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ReportPage(
                    type: ReportTargetType.account,
                    targetId: userId,
                  ),
                ),
              ),
            ),
            const _SecurityTile(
              icon: Icons.delete_outline,
              label: 'Eliminar mi cuenta',
              route: AppRoutes.deleteAccount,
              destructive: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _SecurityTile extends StatelessWidget {
  const _SecurityTile({
    required this.icon,
    required this.label,
    required this.route,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final String route;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: destructive ? scheme.error : null),
      title: Text(
        label,
        style: destructive ? TextStyle(color: scheme.error) : null,
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(route),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            active ? Icons.check_circle : Icons.cancel,
            color: active ? scheme.primary : scheme.outline,
            size: 20,
          ),
          const SizedBox(width: 8),
          Text(label),
          const Spacer(),
          Text(
            active ? 'Activo' : 'Inactivo',
            style: TextStyle(color: active ? scheme.primary : scheme.outline),
          ),
        ],
      ),
    );
  }
}
