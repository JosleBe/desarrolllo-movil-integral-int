import 'package:flutter/material.dart';
import '../../../core/config/env.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/theme_providers.dart';
import '../../../core/widgets/skeleton.dart';
import '../../admin/domain/audit_entry.dart';
import '../../admin/presentation/providers/admin_providers.dart';
import '../../catalog/presentation/my_listings_page.dart';
import '../../rentals/presentation/my_bookings_page.dart';
import '../../rentals/presentation/my_rentals_page.dart';
import '../../rentals/presentation/payment_history_page.dart';
import '../../rentals/presentation/providers/rentals_providers.dart';
import '../../rentals/presentation/seller_earnings_page.dart';
import '../../reviews/presentation/providers/reputation_providers.dart';
import '../../reviews/presentation/widgets/review_stars.dart';
import '../data/vouch_repository.dart';
import '../domain/auth_repository.dart';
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

    return Scaffold(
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
                    _ProfileHeader(user: user),
                    const SizedBox(height: 16),
                    if (restricted) const _RestrictedBanner(),
                    _PermissionsCard(
                      userId: user.id,
                      permissions: user.permissions,
                    ),
                    const SizedBox(height: 16),
                    _CreditCard(userId: user.id),
                    const SizedBox(height: 16),
                    _MyReputationCard(userId: user.id),
                    const SizedBox(height: 16),
                    _VouchCard(userId: user.id, badges: user.badges),
                    const SizedBox(height: 16),
                    _HistoryCard(permissions: user.permissions),
                    const SizedBox(height: 16),
                    const _AppearanceCard(),
                    const SizedBox(height: 16),
                    const _SecurityCard(),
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

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final initials = user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final roles = [
      if (user.permissions.renter) 'Rentador',
      if (user.permissions.seller) 'Vendedor',
      if (user.permissions.reception) 'Recepción',
      if (user.permissions.admin) 'Admin',
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF007A5E), Color(0xFF053B2E)],
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF007A5E),
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                  ),
                ),
                Text(user.email, style: const TextStyle(color: Colors.white)),
                if (roles.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final role in roles)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            child: Text(
                              role,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Permisos de la cuenta y, si alguno está suspendido, el motivo (HU-24).
class _PermissionsCard extends ConsumerWidget {
  const _PermissionsCard({required this.userId, required this.permissions});

  final String userId;
  final UserPermissions permissions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(permissionHistoryProvider(userId)).value ?? [];

    /// Último motivo de suspensión vigente para un permiso.
    String? reasonFor(ManagedPermission permission, bool active) {
      if (active) return null;
      for (final entry in history) {
        if (!entry.target.endsWith('permiso ${permission.label}')) continue;
        if (entry.action == AuditAction.permissionSuspended) {
          return entry.reason;
        }
        return null;
      }
      return null;
    }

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
            _PermissionRow(
              label: 'Rentador',
              active: permissions.renter,
              reason: reasonFor(ManagedPermission.renter, permissions.renter),
            ),
            _PermissionRow(
              label: 'Vendedor',
              active: permissions.seller,
              reason: reasonFor(ManagedPermission.seller, permissions.seller),
            ),
          ],
        ),
      ),
    );
  }
}

/// Saldo a favor y su historial de movimientos (HU-40).
class _CreditCard extends ConsumerWidget {
  const _CreditCard({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final balance = ref.watch(creditBalanceProvider(userId));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: balance.when(
          loading: () => const SkeletonBox(height: 56),
          error: (_, _) => const Text('No pudimos cargar tu saldo.'),
          data: (value) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Saldo a favor',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    '\$${value.balance.toStringAsFixed(2)}',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Se aplica como descuento al pagar tu próxima renta.',
                style: theme.textTheme.bodySmall,
              ),
              if (value.movements.isNotEmpty) ...[
                const SizedBox(height: 8),
                for (final m in value.movements.reversed.take(5))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(
                      m.isCredit
                          ? Icons.arrow_downward_rounded
                          : Icons.arrow_upward_rounded,
                      color: m.isCredit ? scheme.primary : scheme.error,
                    ),
                    title: Text(m.reason),
                    subtitle: Text(
                      '${m.createdAt.day.toString().padLeft(2, '0')}/'
                      '${m.createdAt.month.toString().padLeft(2, '0')}/'
                      '${m.createdAt.year}',
                    ),
                    trailing: Text(
                      '${m.isCredit ? '+' : '-'}'
                      '\$${m.amount.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: m.isCredit ? scheme.primary : scheme.error,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MyReputationCard extends ConsumerWidget {
  const _MyReputationCard({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reputation = ref.watch(userReputationProvider(userId));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: reputation.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(8),
              child: CircularProgressIndicator(),
            ),
          ),
          error: (_, _) => const Text('No pudimos cargar tu reputación.'),
          data: (value) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mi reputación',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (value.hasReviews)
                Row(
                  children: [
                    ReviewStars(rating: value.average, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      '${value.average.toStringAsFixed(1)} de 5',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                )
              else
                Text(
                  'Aún no tienes reseñas.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              const SizedBox(height: 8),
              Text(
                '${value.reviewCount} '
                '${value.reviewCount == 1 ? 'reseña' : 'reseñas'} · '
                '${value.completedRentals} rentas completadas',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VouchCard extends ConsumerWidget {
  const _VouchCard({required this.userId, required this.badges});

  final String userId;
  final List<String> badges;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(vouchStatusProvider(userId));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: status.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(8),
              child: CircularProgressIndicator(),
            ),
          ),
          error: (_, _) => const Text('No pudimos cargar tus avales.'),
          data: (value) {
            final allBadges = <String>[...badges];
            if (value == VouchStatus.endorsed &&
                !allBadges.contains(value.label)) {
              allBadges.add(value.label);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aval e insignias',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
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
                    Text(value.label),
                  ],
                ),
                if (allBadges.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final badge in allBadges)
                        Chip(
                          avatar: const Icon(Icons.badge_outlined, size: 16),
                          label: Text(badge),
                        ),
                    ],
                  ),
                ],
                if (value == VouchStatus.none)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () async {
                        await ref.read(requestVouchProvider)(userId);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            const SnackBar(
                              content: Text('Solicitud de aval enviada'),
                            ),
                          );
                      },
                      icon: const Icon(Icons.verified_user_outlined),
                      label: const Text('Solicitar aval'),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Historial general del usuario (HU-04): rentas y publicaciones con su
/// estado. Siempre visible; las secciones sin permiso activo se abren en
/// modo solo lectura (HU-04, HU-05).
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.permissions});

  final UserPermissions permissions;

  @override
  Widget build(BuildContext context) {
    final renterReadOnly = !permissions.renter;
    final sellerReadOnly = !permissions.seller;

    Widget tile(IconData icon, String title, Widget page, {String? subtitle}) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => page)),
      );
    }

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
            tile(
              Icons.shopping_bag_outlined,
              'Mis solicitudes de renta',
              const MyBookingsPage(readOnly: true),
              subtitle: renterReadOnly ? 'Solo lectura' : null,
            ),
            tile(
              Icons.move_to_inbox_outlined,
              'Solicitudes recibidas',
              MyRentalsPage(readOnly: sellerReadOnly, standalone: true),
              subtitle: sellerReadOnly ? 'Solo lectura' : null,
            ),
            tile(
              Icons.inventory_2_outlined,
              'Mis publicaciones',
              const MyListingsPage(readOnly: true),
              subtitle: sellerReadOnly ? 'Solo lectura' : null,
            ),
            tile(
              Icons.receipt_long_outlined,
              'Historial de pagos y comprobantes',
              const PaymentHistoryPage(),
              subtitle: 'Descarga comprobantes en PDF',
            ),
            if (permissions.seller)
              tile(
                Icons.insights_outlined,
                'Mis ganancias e ingresos',
                const SellerEarningsPage(),
                subtitle: 'Métricas y rendimiento por artículo',
              ),
          ],
        ),
      ),
    );
  }
}

/// Tema claro, oscuro o del sistema; se guarda en el dispositivo (HU-49).
class _AppearanceCard extends ConsumerWidget {
  const _AppearanceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Apariencia', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Se guarda en este dispositivo.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Claro'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Oscuro'),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.settings_suggest_outlined),
                  label: Text('Sistema'),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (value) =>
                  ref.read(themeModeProvider.notifier).setMode(value.first),
            ),
          ],
        ),
      ),
    );
  }
}

/// Seguridad y ciclo de vida de la cuenta (HU-29, HU-30, HU-31).
class _SecurityCard extends StatelessWidget {
  const _SecurityCard();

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
            if (!Env.isProd)
              const _SecurityTile(
                icon: Icons.build_outlined,
                label: 'Panel de modos y ambientes',
                route: AppRoutes.modosDemo,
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
  const _PermissionRow({
    required this.label,
    required this.active,
    this.reason,
  });

  final String label;
  final bool active;

  /// Motivo de la suspensión, si la hubo (HU-24).
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                active ? Icons.check_circle : Icons.cancel,
                color: active ? scheme.primary : scheme.error,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(label),
              const Spacer(),
              Text(
                active
                    ? 'Activo'
                    : (reason != null ? 'Suspendido' : 'Inactivo'),
                style: TextStyle(
                  color: active ? scheme.primary : scheme.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (reason != null)
            Padding(
              padding: const EdgeInsets.only(left: 28, top: 2),
              child: Text(
                'Motivo: $reason',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.error),
              ),
            ),
        ],
      ),
    );
  }
}
