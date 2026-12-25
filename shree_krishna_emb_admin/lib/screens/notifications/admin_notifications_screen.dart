import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/intl.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart'
    show AppNotificationModel, AppNotificationType;
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';

import '../../bloc/notifications/admin_notifications_cubit.dart';
import '../../core/utils/app_breakpoints.dart';
import '../../l10n/app_localization.dart';

/// Embeddable NOTIFICATIONS content — no `Scaffold`/`AppAppBar` — rendered
/// inside the dashboard shell's content area (the shell already supplies the
/// app bar/chrome), same pattern as Settings/User Management.
///
/// Shared admin inbox: purchase alerts + broadcast confirmations written to
/// `admin_notifications`. Unread items are highlighted; tapping an item
/// marks it read (order/design deep-link navigation is a future enhancement
/// — for now the item's data is display-only to avoid an extra per-item
/// fetch).
class AdminNotificationsView extends StatelessWidget {
  const AdminNotificationsView({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<AdminNotificationsCubit, AdminNotificationsState>(
      bloc: GetIt.instance<AdminNotificationsCubit>(),
      builder: (context, state) {
        final hasUnread = state.unreadCount > 0;
        final isMobile = AppBreakpoints.isMobile(context);
        return Column(
          children: [
            if (!isMobile || hasUnread)
              Padding(
                padding: isMobile
                    ? const EdgeInsets.fromLTRB(16, 4, 8, 4)
                    : const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // The phone app bar already shows the title.
                    Expanded(
                      child: isMobile
                          ? const SizedBox.shrink()
                          : Text(
                              s.adminNotificationsTitle,
                              style: AppTextStyles.headlineMedium(
                                color: colorScheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                    ),
                    TextButton(
                      onPressed: hasUnread
                          ? () => GetIt.instance<AdminNotificationsCubit>()
                                .markAllRead()
                          : null,
                      child: Text(
                        s.markAllRead,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: state.items.isEmpty
                  ? AppEmptyState(message: s.noAdminNotifications)
                  : ListView.separated(
                      itemCount: state.items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final n = state.items[i];
                        return Dismissible(
                          key: ValueKey(n.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            color: colorScheme.errorContainer,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Icon(
                              Icons.delete_outline,
                              color: colorScheme.onErrorContainer,
                            ),
                          ),
                          onDismissed: (_) =>
                              GetIt.instance<AdminNotificationsCubit>().delete(
                                n.id,
                              ),
                          child: AdminNotificationTile(
                            notification: n,
                            colorScheme: colorScheme,
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// Shared notification row used by both the full [AdminNotificationsView]
/// list and the header-bell preview popup.
class AdminNotificationTile extends StatelessWidget {
  final AppNotificationModel notification;
  final ColorScheme colorScheme;

  const AdminNotificationTile({
    super.key,
    required this.notification,
    required this.colorScheme,
  });

  IconData get _icon => switch (notification.type) {
    AppNotificationType.purchase => Icons.shopping_bag_outlined,
    AppNotificationType.broadcast => Icons.campaign_outlined,
    AppNotificationType.newDesign => Icons.brush_outlined,
  };

  // createdAt is stored in UTC; show it in the admin's own time zone.
  String _timestamp() =>
      DateFormat('dd MMM, hh:mm a').format(notification.createdAt.toLocal());

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        _tile(narrow: constraints.maxWidth < AppBreakpoints.compactContent),
  );

  Widget _tile({required bool narrow}) {
    final n = notification;
    final time = Text(
      _timestamp(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 11),
    );
    final body = Text(
      n.body,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: colorScheme.onSurfaceVariant),
    );
    return ListTile(
      leading: Icon(
        _icon,
        color: n.read ? colorScheme.outline : colorScheme.primary,
      ),
      title: Text(
        n.title,
        maxLines: narrow ? 2 : 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: narrow ? 14 : null,
          fontWeight: n.read ? FontWeight.w500 : FontWeight.w700,
          color: colorScheme.onSurface,
        ),
      ),
      // Beside the text the time would take a third of a phone's width.
      subtitle: narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [body, const SizedBox(height: 4), time],
            )
          : body,
      trailing: narrow ? null : time,
      tileColor: n.read
          ? null
          : colorScheme.primaryContainer.withValues(alpha: 0.18),
      onTap: n.read
          ? null
          : () => GetIt.instance<AdminNotificationsCubit>().markRead(n.id),
    );
  }
}
