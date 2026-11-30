import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_state_views.dart';
import 'providers/account_providers.dart';

/// Avisos de la cuenta (HU-27: motivo de la moderación).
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
            itemBuilder: (context, index) => Card(
              child: ListTile(
                leading: Icon(
                  items[index].isRead
                      ? Icons.notifications_none
                      : Icons.notifications_active,
                ),
                title: Text(items[index].title),
                subtitle: Text(items[index].message),
                trailing: items[index].isRead
                    ? null
                    : TextButton(
                        onPressed: () => ref
                            .read(accountActionsProvider)
                            .markNotificationRead(items[index].id),
                        child: const Text('Marcar leído'),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}
