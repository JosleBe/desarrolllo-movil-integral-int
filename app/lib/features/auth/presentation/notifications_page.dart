import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/widgets/async_state_views.dart';
import '../domain/account.dart';
import 'providers/account_providers.dart';

/// Avisos de la cuenta (HU-27, HU-52).
///
/// Cada aviso tiene un tipo y, si corresponde, la renta asociada. Al
/// tocarlo se marca como leído y se abre el detalle de esa renta.
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Avisos')),
      body: notifications.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          error: e,
          onRetry: () => ref.invalidate(notificationsProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const AppEmptyView(
              icon: Icons.notifications_none,
              message: 'No tienes avisos.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = items[index];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Icon(_iconFor(item.type), size: 20),
                  ),
                  title: Text(item.title),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(item.message),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Chip(
                            label: Text(item.type.label),
                            visualDensity: VisualDensity.compact,
                          ),
                          if (!item.isRead)
                            Text(
                              'Sin leer',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  trailing: item.rentalId == null
                      ? null
                      : const Icon(Icons.chevron_right),
                  onTap: () async {
                    await ref
                        .read(accountActionsProvider)
                        .markNotificationRead(item.id);
                    if (!context.mounted) return;
                    final rentalId = item.rentalId;
                    if (rentalId != null) {
                      context.push(AppRoutes.rentalDetail(rentalId));
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  IconData _iconFor(NotificationType type) {
    return switch (type) {
      NotificationType.rental => Icons.receipt_long_outlined,
      NotificationType.account => Icons.manage_accounts_outlined,
      NotificationType.moderation => Icons.gavel_outlined,
      NotificationType.message => Icons.chat_bubble_outline,
      NotificationType.system => Icons.notifications_none,
      NotificationType.approved => Icons.check_circle_outline,
      NotificationType.rejected => Icons.cancel_outlined,
      NotificationType.payment => Icons.payments_outlined,
      NotificationType.returned => Icons.assignment_turned_in_outlined,
      NotificationType.credit => Icons.account_balance_wallet_outlined,
      NotificationType.lateFee => Icons.schedule_outlined,
    };
  }
}
