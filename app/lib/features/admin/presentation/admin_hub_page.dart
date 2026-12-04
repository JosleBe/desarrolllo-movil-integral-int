import 'package:flutter/material.dart';

import '../../reports/presentation/reports_page.dart';
import 'audit_log_page.dart';
import 'categories_management_page.dart';
import 'dashboard_page.dart';
import 'incidences_page.dart';
import 'moderation_page.dart';
import 'user_management_page.dart';

/// Hub del módulo de Administración (Épica 5).
///
/// Agrupa las herramientas del Administrador: incidencias (HU-23),
/// usuarios y permisos (HU-24/25), bitácora (HU-26) y moderación (HU-27).
class AdminHubPage extends StatelessWidget {
  const AdminHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final options = <_AdminOption>[
      const _AdminOption(
        label: 'Dashboard de métricas',
        description: 'Usuarios, rentas, ingresos e incidencias por periodo',
        icon: Icons.insights_outlined,
        page: DashboardPage(),
      ),
      const _AdminOption(
        label: 'Reportes',
        description: 'Cuentas, publicaciones y mensajes reportados',
        icon: Icons.flag_outlined,
        page: ReportsPage(),
      ),
      const _AdminOption(
        label: 'Incidencias',
        description: 'Revisar y resolver reportes',
        icon: Icons.report_problem_outlined,
        page: IncidencesPage(),
      ),
      const _AdminOption(
        label: 'Usuarios y permisos',
        description: 'Suspender o reactivar permisos',
        icon: Icons.manage_accounts_outlined,
        page: UserManagementPage(),
      ),
      const _AdminOption(
        label: 'Bitácora de auditoría',
        description: 'Historial de acciones críticas',
        icon: Icons.history,
        page: AuditLogPage(),
      ),
      const _AdminOption(
        label: 'Moderar catálogo',
        description: 'Pausar o retirar publicaciones',
        icon: Icons.gavel_outlined,
        page: ModerationPage(),
      ),
      const _AdminOption(
        label: 'Categorías',
        description: 'Crear, editar y desactivar categorías',
        icon: Icons.category_outlined,
        page: CategoriesManagementPage(),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : (constraints.maxWidth >= 600 ? 3 : 2);
        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 132,
          ),
          itemCount: options.length,
          itemBuilder: (context, index) => _AdminTile(option: options[index]),
        );
      },
    );
  }
}

class _AdminTile extends StatelessWidget {
  const _AdminTile({required this.option});

  final _AdminOption option;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: InkWell(
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => option.page)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(option.icon, color: scheme.onPrimaryContainer),
              ),
              const Spacer(),
              Text(
                option.label,
                style: theme.textTheme.titleSmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                option.description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
class _AdminOption {
  const _AdminOption({
    required this.label,
    required this.description,
    required this.icon,
    required this.page,
  });

  final String label;
  final String description;
  final IconData icon;
  final Widget page;
}
