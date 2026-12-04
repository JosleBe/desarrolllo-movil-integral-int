import 'package:flutter/material.dart';

import '../../admin/presentation/admin_hub_page.dart';
import '../../catalog/presentation/my_listings_page.dart';
import '../../reception/presentation/reception_home_page.dart';
import '../../rentals/presentation/my_rentals_page.dart';

/// Sección "Vender" del Vendedor: sus publicaciones (HU-06/07) y las
/// solicitudes y rentas de sus artículos (HU-12, HU-38).
class SellerHubPage extends StatelessWidget {
  const SellerHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 2,
      child: Column(
        children: [
          _PillTabs(labels: ['Mis publicaciones', 'Solicitudes y rentas']),
          Expanded(
            child: TabBarView(children: [MyListingsPage(), MyRentalsPage()]),
          ),
        ],
      ),
    );
  }
}

/// Sección "Gestión" para los roles operativos: Recepción y/o
/// Administrador. Si la cuenta tiene un solo rol, muestra ese directamente.
class ManagementHubPage extends StatelessWidget {
  const ManagementHubPage({
    required this.reception,
    required this.admin,
    super.key,
  });

  final bool reception;
  final bool admin;

  @override
  Widget build(BuildContext context) {
    if (reception && !admin) return const ReceptionHomePage();
    if (admin && !reception) return const AdminHubPage();
    return const DefaultTabController(
      length: 2,
      child: Column(
        children: [
          _PillTabs(labels: ['Recepción', 'Administración']),
          Expanded(
            child: TabBarView(children: [ReceptionHomePage(), AdminHubPage()]),
          ),
        ],
      ),
    );
  }
}

/// Pestañas en forma de píldora (segmentado), estilo apps de movilidad.
class _PillTabs extends StatelessWidget {
  const _PillTabs({required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        height: 48,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(999),
        ),
        child: TabBar(
          dividerColor: Colors.transparent,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          labelColor: scheme.onSurface,
          unselectedLabelColor: scheme.onSurfaceVariant,
          tabs: [for (final label in labels) Tab(text: label, height: 40)],
        ),
      ),
    );
  }
}
