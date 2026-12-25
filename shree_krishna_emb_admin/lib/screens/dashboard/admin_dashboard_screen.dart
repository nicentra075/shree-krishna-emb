import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:shree_krishna_emb_admin/core/auth/access_policy.dart';
import 'package:shree_krishna_emb_admin/core/utils/app_breakpoints.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/categories_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/collections_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/designs_cubit.dart';
import 'package:intl/intl.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb_admin/bloc/admin_auth/admin_auth_bloc.dart';
import 'package:shree_krishna_emb_admin/bloc/dashboard/dashboard_stats_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/notifications/admin_notifications_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/user_management/user_list_bloc.dart';
import 'package:shree_krishna_emb_admin/data/datasources/firebase_dashboard_stats_datasource.dart'
    show DashboardStats;
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';
import 'package:shree_krishna_emb_admin/routes/app_routes.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/user_list_repository.dart';
import 'package:shree_krishna_emb_admin/screens/media/media_content_view.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/design_store_content_view.dart';
import 'package:shree_krishna_emb_admin/screens/notifications/admin_notifications_popup.dart';
import 'package:shree_krishna_emb_admin/screens/notifications/admin_notifications_screen.dart';
import 'package:shree_krishna_emb_admin/screens/payouts/payouts_content_view.dart';
import 'package:shree_krishna_emb_admin/screens/reports/reports_content_view.dart';
import 'package:shree_krishna_emb_admin/screens/settings/settings_content_view.dart';
import 'package:shree_krishna_emb_admin/screens/transactions/transactions_content_view.dart';
import 'package:shree_krishna_emb_admin/screens/user_management/desktop_user_list_view.dart';
import 'package:shree_krishna_emb_admin/screens/user_management/mobile_user_list_view.dart';
import 'package:shree_krishna_emb_admin/theme/app_theme.dart';
import 'package:shree_krishna_emb_admin/widgets/brand_logo.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  String _selectedSection = 'dashboard'; // Track selected sidebar section

  /// Role-based capabilities of the signed-in staff member (admin/designer).
  AccessPolicy get _policy {
    final authState = GetIt.instance<AdminAuthBloc>().state;
    return AccessPolicy(
      authState is AdminAuthAuthenticated ? authState.role : 'admin',
    );
  }

  /// Uid to scope dashboard data to when the signed-in staff member is a
  /// designer (D2); null for admins (platform-wide view).
  String? get _scopeUid {
    final authState = GetIt.instance<AdminAuthBloc>().state;
    if (authState is AdminAuthAuthenticated && _policy.isDesigner) {
      return authState.adminId;
    }
    return null;
  }

  /// Key for the mobile Scaffold so the app-bar menu button can open the
  /// drawer (Scaffold.of(context) from the build context can't reach it).
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Key on the bell's container so the notifications preview popup can be
  /// anchored to its on-screen position.
  final GlobalKey _notificationBellKey = GlobalKey();
  OverlayEntry? _notificationsOverlay;

  @override
  void initState() {
    super.initState();
    // Start the shared admin notifications feed as soon as we know who the
    // signed-in admin is — the dashboard only mounts post-auth, so the
    // current AdminAuthBloc state already has it.
    final authState = GetIt.instance<AdminAuthBloc>().state;
    // The admin-notifications inbox is admin-only (rules deny designers).
    if (authState is AdminAuthAuthenticated && _policy.canBroadcast) {
      GetIt.instance<AdminNotificationsCubit>().start(authState.adminId);
    }
  }

  @override
  void dispose() {
    _notificationsOverlay?.remove();
    _notificationsOverlay = null;
    super.dispose();
  }

  /// Opens (or closes, if already open) the last-5 notifications preview
  /// popup anchored below the header bell.
  void _toggleNotificationsPopup(BuildContext context) {
    if (_notificationsOverlay != null) {
      _closeNotificationsPopup();
      return;
    }
    final renderBox =
        _notificationBellKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final bellOffset = renderBox.localToGlobal(Offset.zero);
    final bellSize = renderBox.size;
    final screenSize = MediaQuery.of(context).size;
    final isMobile = AppBreakpoints.isMobile(context);

    _notificationsOverlay = OverlayEntry(
      builder: (overlayContext) {
        return Stack(
          children: [
            // Transparent barrier: tapping outside the popup dismisses it.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeNotificationsPopup,
              ),
            ),
            Positioned(
              top: bellOffset.dy + bellSize.height + 8,
              // Spans the screen on phones, where the bell is not at the edge.
              left: isMobile ? 12 : null,
              right: isMobile
                  ? 12
                  : (screenSize.width - bellOffset.dx - bellSize.width).clamp(
                      8.0,
                      screenSize.width - 8.0,
                    ),
              child: AdminNotificationsPopup(
                onClose: _closeNotificationsPopup,
                onViewMore: () =>
                    setState(() => _selectedSection = 'notifications'),
              ),
            ),
          ],
        );
      },
    );
    Overlay.of(context).insert(_notificationsOverlay!);
  }

  void _closeNotificationsPopup() {
    _notificationsOverlay?.remove();
    _notificationsOverlay = null;
  }

  /// Build up-to-2-letter initials from a display name for the avatar.
  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return 'A';
    final letters = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return letters.isEmpty ? 'A' : letters;
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = AppBreakpoints.isMobile(context);

    // Rebuild the dashboard subtree (sidebar, app bar, content) when the app
    // language changes. The already-pushed route won't rebuild just because
    // MaterialApp does, so this screen listens to the locale notifier directly.
    return ValueListenableBuilder<String>(
      valueListenable: AppLocalization.localeNotifier,
      builder: (context, _, _) {
        // Leave the dashboard only after the session is actually cleared,
        // so a refresh after sign-out can never restore it
        return BlocListener<AdminAuthBloc, AdminAuthState>(
          listener: (context, state) {
            if (state is AdminAuthUnauthenticated) {
              Navigator.of(
                context,
              ).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
            } else if (state is AdminAuthError) {
              AppSnackbar.showError(state.message);
            } else if (state is AdminAuthAuthenticated) {
              // Covers re-login as a different admin while the dashboard is
              // already mounted (initState only catches the first sign-in).
              GetIt.instance<AdminNotificationsCubit>().start(state.adminId);
            }
          },
          child: isMobile
              // Mobile layout with drawer
              ? Scaffold(
                  key: _scaffoldKey,
                  appBar: _buildMobileAppBar(),
                  drawer: _buildSidebar(),
                  // Keeps content clear of notches and the home indicator.
                  body: SafeArea(top: false, child: _buildContent()),
                )
              // Desktop layout with fixed sidebar
              : Scaffold(
                  body: Row(
                    children: [
                      // Sidebar (fixed left)
                      _buildSidebar(),
                      // Main content area (right side)
                      Expanded(
                        child: SafeArea(
                          left: false,
                          child: Column(
                            children: [
                              // App bar
                              _buildAppBar(),
                              // Main content
                              Expanded(child: _buildContent()),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }

  // Build content based on selected section
  Widget _buildContent() {
    // Server rules enforce this too — the UI just never routes a designer
    // into an admin-only section (deep links / stale state fall back to
    // the dashboard).
    switch (_selectedSection) {
      case 'user_management':
        if (!_policy.canManageUsers) return _buildDashboardContent();
        return _buildUserManagementContent();
      case 'settings':
        return const SettingsContentView();
      case 'store':
        return const DesignStoreContentView();
      case 'media':
        if (!_policy.canManageMedia) return _buildDashboardContent();
        return const MediaContentView();
      case 'transactions':
        return const TransactionsContentView();
      case 'reports':
        return const ReportsContentView();
      case 'payouts':
        return const PayoutsContentView();
      case 'notifications':
        if (!_policy.canBroadcast) return _buildDashboardContent();
        return const AdminNotificationsView();
      default:
        return _buildDashboardContent();
    }
  }

  // Dashboard content
  Widget _buildDashboardContent() {
    final isMobile = AppBreakpoints.isMobile(context);

    return BlocProvider<DashboardStatsCubit>(
      create: (_) =>
          GetIt.instance<DashboardStatsCubit>()..load(authorUid: _scopeUid),
      child: BlocBuilder<DashboardStatsCubit, DashboardStatsState>(
        builder: (context, statsState) {
          return SingleChildScrollView(
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                SizedBox(height: isMobile ? 16 : 32),
                _buildKPISection(isMobile, statsState),
                SizedBox(height: isMobile ? 16 : 32),
                if (!isMobile)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Approval-queue + system-health cards removed for
                      // Phase 1 (they were hardcoded mockups; approval queue
                      // is a Phase 2 feature).
                      Expanded(
                        child: Column(
                          children: [
                            _buildRevenueSection(isMobile, statsState),
                            const SizedBox(height: 24),
                            _buildRecentActivitySection(),
                          ],
                        ),
                      ),
                    ],
                  )
                else
                  Column(
                    children: [
                      _buildRevenueSection(isMobile, statsState),
                      const SizedBox(height: 24),
                      _buildRecentActivitySection(),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  // User Management content with proper Material wrapper
  Widget _buildUserManagementContent() {
    final isMobile = AppBreakpoints.isMobile(context);

    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: BlocProvider(
        create: (context) =>
            UserListBloc(repository: GetIt.instance<UserListRepository>()),
        child: isMobile
            ? const MobileUserListView()
            : const DesktopUserListView(),
      ),
    );
  }

  /// Name of the open section, shown in the phone app bar.
  String get _sectionTitle {
    final strings = AppLocalization.strings;
    return switch (_selectedSection) {
      'user_management' when _policy.canManageUsers => strings.users,
      'settings' => strings.settings,
      'store' => strings.designStore,
      'media' when _policy.canManageMedia => strings.media,
      'transactions' => strings.transactions,
      'reports' => strings.reports,
      'payouts' => strings.payouts,
      'notifications' when _policy.canBroadcast =>
        strings.adminNotificationsTitle,
      _ => strings.dashboard,
    };
  }

  /// Phone app bar: menu, section name, search, notifications and account.
  /// Theme, settings and sign-out live in the account menu to save space.
  PreferredSizeWidget _buildMobileAppBar() {
    final colorScheme = Theme.of(context).colorScheme;
    final strings = AppLocalization.strings;
    return AppAppBar(
      title: _sectionTitle,
      titleStyle: AppTextStyles.headlineMedium(
        color: colorScheme.onSurface,
        fontWeight: FontWeight.w700,
      ).copyWith(fontSize: 20),
      elevation: 0,
      leading: IconButton(
        icon: Icon(Icons.menu, color: colorScheme.onSurface),
        tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
        onPressed: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      actions: [
        IconButton(
          icon: Icon(Icons.search, color: colorScheme.onSurfaceVariant),
          tooltip: strings.search,
          visualDensity: VisualDensity.compact,
          onPressed: () => _openGlobalSearch(context),
        ),
        if (_policy.canBroadcast)
          _buildNotificationBell(
            color: colorScheme.onSurfaceVariant,
            visualDensity: VisualDensity.compact,
          ),
        _buildAccountMenu(),
        const SizedBox(width: 4),
      ],
    );
  }

  /// Name shown for the signed-in staff member.
  String _displayName(AdminAuthState authState) {
    if (authState is! AdminAuthAuthenticated) return 'Admin User';
    if (authState.name.isNotEmpty) return authState.name;
    return authState.email.contains('@')
        ? authState.email.split('@').first
        : 'Admin User';
  }

  Widget _buildAvatar(String displayName, {double size = 40}) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.primaryDark,
      ),
      child: Text(
        _initials(displayName),
        style: AppTextStyles.labelMedium(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  /// Avatar that opens the account details plus theme, settings and sign-out.
  Widget _buildAccountMenu() {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    PopupMenuItem<VoidCallback> item(
      IconData icon,
      String label,
      VoidCallback onSelected,
    ) => PopupMenuItem(
      value: onSelected,
      child: Row(
        children: [
          Icon(icon, size: 20, color: colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.bodyMedium(color: colorScheme.onSurface),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );

    return BlocBuilder<AdminAuthBloc, AdminAuthState>(
      builder: (context, authState) {
        final displayName = _displayName(authState);
        final isAuthed = authState is AdminAuthAuthenticated;
        final role = isAuthed ? authState.role : '';
        return PopupMenuButton<VoidCallback>(
          tooltip: strings.profile,
          position: PopupMenuPosition.under,
          constraints: const BoxConstraints(minWidth: 240, maxWidth: 280),
          color: colorScheme.surface,
          onSelected: (action) => action(),
          itemBuilder: (_) => [
            PopupMenuItem(
              enabled: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: AppTextStyles.bodyMedium(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (role.isNotEmpty)
                    Text(
                      role.toUpperCase(),
                      style: AppTextStyles.labelSmall(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const PopupMenuDivider(),
            item(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              isDark ? strings.lightMode : strings.darkMode,
              () => this.context.read<ThemeCubit>().setMode(
                isDark ? ThemeMode.light : ThemeMode.dark,
              ),
            ),
            item(
              Icons.settings_outlined,
              strings.settings,
              () => setState(() => _selectedSection = 'settings'),
            ),
            item(
              Icons.logout,
              strings.logout,
              () => _confirmLogout(this.context),
            ),
          ],
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: _buildAvatar(displayName, size: 32),
          ),
        );
      },
    );
  }

  /// Bell with the unread count; opens the notifications preview.
  Widget _buildNotificationBell({
    required Color color,
    VisualDensity? visualDensity,
  }) {
    return BlocBuilder<AdminNotificationsCubit, AdminNotificationsState>(
      bloc: GetIt.instance<AdminNotificationsCubit>(),
      builder: (context, notifState) {
        final unread = notifState.unreadCount;
        return Stack(
          key: _notificationBellKey,
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            IconButton(
              icon: const Icon(Icons.notifications_outlined, size: 24),
              color: color,
              tooltip: AppLocalization.strings.adminNotificationsTitle,
              visualDensity: visualDensity,
              onPressed: () => _toggleNotificationsPopup(this.context),
            ),
            if (unread > 0)
              Positioned(
                right: 4,
                top: 4,
                // Taps on the badge reach the button below it.
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.error,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      unread > 9 ? '9+' : '$unread',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onError,
                        fontSize: 9,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // Desktop app bar
  Widget _buildAppBar() {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Row(
          children: [
            const SizedBox(width: 8),
            Expanded(
              // Acts as a launcher: tapping opens the global search dialog
              // (designs / categories / collections by name).
              child: Semantics(
                button: true,
                child: Material(
                  color: colorScheme.surfaceContainerLowest,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                      color: colorScheme.onSurface.withValues(alpha: 0.38),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openGlobalSearch(context),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search,
                            color: colorScheme.onSurface.withValues(
                              alpha: 0.75,
                            ),
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              AppLocalization.strings.searchPlaceholder,
                              style: AppTextStyles.bodyMedium(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.75,
                                ),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            // Dark / light mode toggle
            BlocBuilder<ThemeCubit, ThemeMode>(
              builder: (context, themeMode) {
                final isDark = Theme.of(context).brightness == Brightness.dark;
                return IconButton(
                  tooltip: isDark
                      ? AppLocalization.strings.lightMode
                      : AppLocalization.strings.darkMode,
                  icon: Icon(
                    isDark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    size: 24,
                  ),
                  color: Colors.grey.withValues(alpha: 0.6),
                  onPressed: () => context.read<ThemeCubit>().setMode(
                    isDark ? ThemeMode.light : ThemeMode.dark,
                  ),
                );
              },
            ),
            if (_policy.canBroadcast)
              _buildNotificationBell(color: Colors.grey.withValues(alpha: 0.6)),
            IconButton(
              icon: const Icon(Icons.settings_outlined, size: 24),
              color: Colors.grey.withValues(alpha: 0.6),
              onPressed: () => setState(() => _selectedSection = 'settings'),
            ),
            const SizedBox(width: 8),
            BlocBuilder<AdminAuthBloc, AdminAuthState>(
              builder: (context, authState) {
                final displayName = _displayName(authState);
                final role = authState is AdminAuthAuthenticated
                    ? authState.role
                    : '';
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    // App bar is laid out with unbounded width, so the Row must
                    // shrink-wrap its children (no flex/Expanded here).
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ConstrainedBox(
                        // A long name must not push the avatar off the bar.
                        constraints: const BoxConstraints(maxWidth: 160),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              displayName,
                              style: AppTextStyles.labelMedium(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (role.isNotEmpty)
                              Text(
                                role.toUpperCase(),
                                style: AppTextStyles.labelSmall(
                                  color: Colors.grey.withValues(alpha: 0.6),
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      _buildAvatar(displayName),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // Sidebar Widget
  Widget _buildSidebar() {
    final isMobile = AppBreakpoints.isMobile(context);

    return Container(
      key: const ValueKey('admin-sidebar'),
      width: isMobile ? 280 : 260,
      decoration: BoxDecoration(
        color: AppTheme.primaryDark,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: SafeArea(
        right: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final header = _buildSidebarHeader(isMobile);
            final menu = _buildSidebarMenu();
            final footer = _buildSidebarFooter();
            // Short screens (a phone in landscape) scroll as one list, or the
            // pinned header and footer would leave no room for the menu.
            if (constraints.maxHeight < 560) {
              return SingleChildScrollView(
                child: Column(children: [header, menu, footer]),
              );
            }
            return Column(
              children: [
                header,
                Expanded(child: SingleChildScrollView(child: menu)),
                footer,
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSidebarHeader(bool isMobile) => Column(
    children: [
      Padding(
        padding: EdgeInsets.all(isMobile ? 20 : 16),
        child: Column(
          children: [
            const BrandLogo(size: 64),
            const SizedBox(height: 12),
            Text(
              AppLocalization.strings.adminPanel,
              style: AppTextStyles.labelMedium(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      const Divider(color: Colors.white24, height: 1),
    ],
  );

  Widget _buildSidebarMenu() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      children: [
        _buildSidebarItem(
          icon: Icons.dashboard_outlined,
          label: AppLocalization.strings.dashboard,
          isActive: _selectedSection == 'dashboard',
          onTap: () => setState(() => _selectedSection = 'dashboard'),
        ),
        // Approval Queue is a Phase 2 feature — no sidebar entry
        // until the screen actually exists.
        _buildSidebarItem(
          icon: Icons.store_outlined,
          label: AppLocalization.strings.designStore,
          isActive: _selectedSection == 'store',
          onTap: () => setState(() => _selectedSection = 'store'),
        ),
        if (_policy.canManageMedia)
          _buildSidebarItem(
            icon: Icons.photo_library_outlined,
            label: AppLocalization.strings.media,
            isActive: _selectedSection == 'media',
            onTap: () => setState(() => _selectedSection = 'media'),
          ),
        if (_policy.canManageUsers)
          _buildSidebarItem(
            icon: Icons.people_outline,
            label: AppLocalization.strings.userManagement,
            isActive: _selectedSection == 'user_management',
            onTap: () => setState(() => _selectedSection = 'user_management'),
          ),
        _buildSidebarItem(
          icon: Icons.swap_horiz,
          label: AppLocalization.strings.transactions,
          isActive: _selectedSection == 'transactions',
          onTap: () => setState(() => _selectedSection = 'transactions'),
        ),
        _buildSidebarItem(
          icon: Icons.account_balance_wallet,
          label: AppLocalization.strings.payouts,
          isActive: _selectedSection == 'payouts',
          onTap: () => setState(() => _selectedSection = 'payouts'),
        ),
        _buildSidebarItem(
          icon: Icons.assessment_outlined,
          label: AppLocalization.strings.reports,
          isActive: _selectedSection == 'reports',
          onTap: () => setState(() => _selectedSection = 'reports'),
        ),
      ],
    ),
  );

  Widget _buildSidebarFooter() => Column(
    children: [
      const Divider(color: Colors.white24, height: 1),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            if (_policy.canBroadcast) ...[
              BlocBuilder<AdminNotificationsCubit, AdminNotificationsState>(
                bloc: GetIt.instance<AdminNotificationsCubit>(),
                builder: (context, notifState) {
                  return _buildSidebarItem(
                    icon: Icons.notifications_outlined,
                    label: AppLocalization.strings.adminNotificationsTitle,
                    isActive: _selectedSection == 'notifications',
                    onTap: () =>
                        setState(() => _selectedSection = 'notifications'),
                    badgeCount: notifState.unreadCount,
                  );
                },
              ),
            ],
            _buildSidebarItem(
              icon: Icons.settings_outlined,
              label: AppLocalization.strings.settings,
              isActive: _selectedSection == 'settings',
              onTap: () => setState(() => _selectedSection = 'settings'),
            ),
            _buildSidebarItem(
              icon: Icons.logout,
              label: AppLocalization.strings.logout,
              isActive: false,
              onTap: () => _confirmLogout(context),
            ),
          ],
        ),
      ),
    ],
  );

  // Confirms before signing out — navigation to login happens via the
  // AdminAuthBloc listener once the session is cleared.
  void _confirmLogout(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: colorScheme.surface,
        title: Text(
          strings.logoutConfirmTitle,
          style: AppTextStyles.headlineMedium(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        content: Text(
          strings.logoutConfirmMessage,
          style: AppTextStyles.bodyMedium(color: colorScheme.onSurfaceVariant),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(strings.cancel),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              context.read<AdminAuthBloc>().add(const AdminSignOutEvent());
            },
            child: Text(
              strings.logout,
              style: const TextStyle(
                color: Color(0xFFFF6B6B),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Sidebar Menu Item
  Widget _buildSidebarItem({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
    int badgeCount = 0,
  }) {
    return Container(
      color: isActive
          ? Colors.white.withValues(alpha: 0.1)
          : Colors.transparent,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            onTap();
            // On mobile the sidebar is a drawer — close it after selecting.
            if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
              _scaffoldKey.currentState?.closeDrawer();
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: isActive ? Colors.white : Colors.white70,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: AppTextStyles.bodyMedium(
                      color: isActive ? Colors.white : Colors.white70,
                      fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (badgeCount > 0)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    constraints: const BoxConstraints(minWidth: 18),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.error,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      badgeCount > 9 ? '9+' : '$badgeCount',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onError,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (isActive)
                  Container(
                    width: 4,
                    height: 20,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Header Section
  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalization.strings.insightsTitle,
          style: AppTextStyles.headlineMedium(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w900,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Text(
          AppLocalization.strings.dashboardWelcome,
          style: AppTextStyles.bodyMedium(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  // KPI Cards Section — live values from DashboardStatsCubit.
  Widget _buildKPISection(bool isMobile, DashboardStatsState statsState) {
    final strings = AppLocalization.strings;
    final stats = statsState.stats;
    final isLoading =
        statsState.status == DashboardStatsStatus.loading ||
        statsState.status == DashboardStatsStatus.initial;
    final isError = statsState.status == DashboardStatsStatus.error;

    String v(int? value) => isLoading || stats == null
        ? '—'
        : NumberFormat.decimalPattern().format(value);
    String money(int? value) => isLoading || stats == null
        ? '—'
        : '₹${NumberFormat.decimalPattern().format(value)}';

    return LayoutBuilder(
      builder: (context, constraints) {
        // Two cards per row on phones, four when there is room.
        final columns = constraints.maxWidth < AppBreakpoints.compactContent
            ? 2
            : 4;
        final gap = isMobile ? 12.0 : 16.0;
        final cardWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isError) ...[
              _buildStatsErrorBanner(context),
              const SizedBox(height: 16),
            ],
            Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                _buildKPICard(
                  width: cardWidth,
                  icon: Icons.receipt_long_outlined,
                  label: strings.totalOrders,
                  value: v(stats?.totalOrders),
                  trend: '${strings.ordersToday}: ${v(stats?.ordersToday)}',
                  trendPositive: true,
                  isLoading: isLoading,
                ),
                _buildKPICard(
                  width: cardWidth,
                  icon: Icons.trending_up,
                  label: strings.totalRevenue,
                  value: money(stats?.revenueTotal),
                  trend:
                      '${strings.revenueToday}: ${money(stats?.revenueToday)}',
                  trendPositive: true,
                  isLoading: isLoading,
                ),
                _buildKPICard(
                  width: cardWidth,
                  icon: Icons.check_circle_outline,
                  label: strings.activeDesigns,
                  value: v(stats?.activeDesigns),
                  trend:
                      '${strings.pendingDesigns}: ${v(stats?.pendingDesigns)}',
                  trendPositive: true,
                  isLoading: isLoading,
                ),
                // Platform-wide user counts are meaningless (and hidden) for
                // a designer-scoped dashboard.
                if (_policy.canSeeAllData)
                  _buildKPICard(
                    width: cardWidth,
                    icon: Icons.people_outline,
                    label: strings.totalUsers,
                    value: v(stats?.totalUsers),
                    trend:
                        '${strings.totalDesigners}: ${v(stats?.totalDesigners)}',
                    trendPositive: true,
                    isLoading: isLoading,
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatsErrorBanner(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final strings = AppLocalization.strings;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFF6B6B).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: const Color(0xFFFF6B6B).withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFFF6B6B), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              strings.error,
              style: AppTextStyles.bodySmall(color: colorScheme.onSurface),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: () =>
                context.read<DashboardStatsCubit>().load(authorUid: _scopeUid),
            child: Text(
              strings.retry,
              style: AppTextStyles.labelMedium(color: colorScheme.primary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // KPI Card Widget
  Widget _buildKPICard({
    required double width,
    required IconData icon,
    required String label,
    required String value,
    required String trend,
    required bool trendPositive,
    bool isLoading = false,
  }) {
    final isMobile = AppBreakpoints.isMobile(context);
    return Container(
      width: width,
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              color: Theme.of(context).colorScheme.primary,
              size: 20,
            ),
          ),
          SizedBox(height: isMobile ? 12 : 16),
          Text(
            label,
            style: AppTextStyles.labelSmall(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: isMobile ? 4 : 8),
          if (isLoading)
            AppShimmer(
              child: Container(
                width: 90,
                height: 24,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            )
          else
            // Large amounts shrink to fit instead of being cut off.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: AppTextStyles.headlineMedium(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w900,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          SizedBox(height: isMobile ? 6 : 12),
          Text(
            trend,
            style: AppTextStyles.bodySmall(
              color: trendPositive
                  ? const Color(0xFF4CAF50)
                  : const Color(0xFFFF6B6B),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // Revenue Section with a live fl_chart line chart (revenue per day).
  Widget _buildRevenueSection(bool isMobile, DashboardStatsState statsState) {
    final colorScheme = Theme.of(context).colorScheme;
    final strings = AppLocalization.strings;
    final stats = statsState.stats;
    final isLoading =
        statsState.status == DashboardStatsStatus.loading ||
        statsState.status == DashboardStatsStatus.initial;
    final money = NumberFormat.decimalPattern();

    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.revenueTrend,
                      style: AppTextStyles.labelMedium(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    if (isLoading || stats == null)
                      AppShimmer(
                        child: Container(
                          width: 140,
                          height: 26,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      )
                    else
                      Text(
                        '₹${money.format(stats.revenue7d)}',
                        style: AppTextStyles.headlineMedium(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w900,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  strings.last7Days,
                  style: AppTextStyles.labelSmall(color: colorScheme.primary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 20 : 24),
          SizedBox(
            height: 160,
            child: isLoading || stats == null
                ? AppShimmer(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  )
                : _buildRevenueChart(stats),
          ),
        ],
      ),
    );
  }

  // Live revenue line chart built from the daily series.
  Widget _buildRevenueChart(DashboardStats stats) {
    final colorScheme = Theme.of(context).colorScheme;
    final points = stats.dailyRevenue;
    if (points.isEmpty) {
      return Center(
        child: Text(
          AppLocalization.strings.noReportData,
          style: AppTextStyles.bodySmall(color: colorScheme.onSurfaceVariant),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    final spots = <FlSpot>[
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), points[i].revenue.toDouble()),
    ];
    final maxRevenue = points
        .map((p) => p.revenue)
        .fold<int>(0, (max, v) => v > max ? v : max);
    final maxY = maxRevenue == 0 ? 10.0 : maxRevenue * 1.2;
    final dayFmt = DateFormat('E');

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: colorScheme.outline.withValues(alpha: 0.15),
            strokeWidth: 1,
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                if (i < 0 || i >= points.length) return const SizedBox();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    dayFmt.format(points[i].day),
                    style: AppTextStyles.labelSmall(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => colorScheme.inverseSurface,
            getTooltipItems: (touchedSpots) => touchedSpots
                .map(
                  (s) => LineTooltipItem(
                    '₹${s.y.toInt()}',
                    AppTextStyles.labelSmall(
                      color: colorScheme.onInverseSurface,
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: colorScheme.primary,
            barWidth: 3,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: colorScheme.primary.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }

  // Recent Activity Section
  Widget _buildRecentActivitySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                AppLocalization.strings.recentActivity,
                style: AppBreakpoints.isMobile(context)
                    ? AppTextStyles.bodyLarge(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      )
                    : AppTextStyles.headlineMedium(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _selectedSection = 'store'),
              child: Text(
                'View All Feed →',
                style: AppTextStyles.labelMedium(
                  color: Theme.of(context).colorScheme.primary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Newest designs added to the system, shown as the activity feed.
        BlocProvider<DesignsCubit>(
          create: (_) => GetIt.instance<DesignsCubit>()..load(),
          child: BlocBuilder<DesignsCubit, DesignsState>(
            builder: (context, state) {
              final colorScheme = Theme.of(context).colorScheme;
              if (state.status == CatalogStatus.loading ||
                  state.status == CatalogStatus.initial) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: AppLoader()),
                );
              }
              final recent = state.designs.take(5).toList();
              if (recent.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      AppLocalization.strings.noData,
                      style: AppTextStyles.bodyMedium(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < recent.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    _buildActivityItem(
                      type: AppLocalization.strings.newDesign,
                      title: recent[i].name,
                      description: (recent[i].authorName ?? '').isNotEmpty
                          ? '${AppLocalization.strings.by} ${recent[i].authorName}'
                          : '',
                      timestamp: _relativeTime(recent[i].createdAt),
                      icon: Icons.assignment_outlined,
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  /// A compact "x minutes/hours/days ago" label for the activity feed.
  String _relativeTime(DateTime dt) {
    final strings = AppLocalization.strings;
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return strings.justNow;
    if (diff.inMinutes < 60) return strings.minutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return strings.hoursAgo(diff.inHours);
    return strings.daysAgo(diff.inDays);
  }

  // Activity Item Widget
  Widget _buildActivityItem({
    required String type,
    required String title,
    required String description,
    required String timestamp,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              color: Theme.of(context).colorScheme.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        type,
                        style: AppTextStyles.labelSmall(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      timestamp,
                      style: AppTextStyles.bodySmall(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: AppTextStyles.bodyMedium(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: AppTextStyles.bodySmall(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Opens the global search dialog. When the admin taps a result the dialog
  /// returns the section to navigate to (currently the Design Store).
  Future<void> _openGlobalSearch(BuildContext context) async {
    final target = await showDialog<String>(
      context: context,
      builder: (_) => const _GlobalSearchDialog(),
    );
    if (target != null && mounted) {
      setState(() => _selectedSection = target);
    }
  }
}

/// Command-palette style global search over designs, categories and collections
/// by name. Returns the section to navigate to (e.g. 'store') when a result is
/// tapped, or null if dismissed.
class _GlobalSearchDialog extends StatefulWidget {
  const _GlobalSearchDialog();

  @override
  State<_GlobalSearchDialog> createState() => _GlobalSearchDialogState();
}

class _GlobalSearchDialogState extends State<_GlobalSearchDialog> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;

    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => GetIt.instance<DesignsCubit>()..load()),
        BlocProvider(create: (_) => GetIt.instance<CategoriesCubit>()..load()),
        BlocProvider(create: (_) => GetIt.instance<CollectionsCubit>()..load()),
      ],
      child: Dialog(
        backgroundColor: colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: AppTextField(
                  controller: _controller,
                  hint: strings.searchPlaceholder,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),
              const Divider(height: 1),
              // Builder gives a context BELOW the providers so the watch()
              // calls inside _results can find the cubits.
              Flexible(
                child: Builder(
                  builder: (ctx) => _results(ctx, colorScheme, strings),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _results(
    BuildContext context,
    ColorScheme colorScheme,
    dynamic strings,
  ) {
    final q = _query.toLowerCase();
    if (q.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Text(
            strings.searchPlaceholder,
            style: AppTextStyles.bodyMedium(
              color: colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    final designs = context
        .watch<DesignsCubit>()
        .state
        .designs
        .where((d) => d.name.toLowerCase().contains(q))
        .take(6)
        .toList();
    final categories = context
        .watch<CategoriesCubit>()
        .state
        .categories
        .where((c) => c.name.toLowerCase().contains(q))
        .take(6)
        .toList();
    final collections = context
        .watch<CollectionsCubit>()
        .state
        .collections
        .where((c) => c.name.toLowerCase().contains(q))
        .take(6)
        .toList();

    if (designs.isEmpty && categories.isEmpty && collections.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Text(
            strings.noData,
            style: AppTextStyles.bodyMedium(
              color: colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        if (designs.isNotEmpty) ...[
          _sectionHeader(strings.designs, colorScheme),
          for (final d in designs)
            _resultTile(
              icon: Icons.image_outlined,
              title: d.name,
              colorScheme: colorScheme,
            ),
        ],
        if (collections.isNotEmpty) ...[
          _sectionHeader(strings.collections, colorScheme),
          for (final c in collections)
            _resultTile(
              icon: Icons.collections_bookmark_outlined,
              title: c.name,
              colorScheme: colorScheme,
            ),
        ],
        if (categories.isNotEmpty) ...[
          _sectionHeader(strings.categories, colorScheme),
          for (final c in categories)
            _resultTile(
              icon: Icons.category_outlined,
              title: c.name,
              colorScheme: colorScheme,
            ),
        ],
      ],
    );
  }

  Widget _sectionHeader(String label, ColorScheme colorScheme) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Text(
      label,
      style: AppTextStyles.labelSmall(
        color: colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w700,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );

  Widget _resultTile({
    required IconData icon,
    required String title,
    required ColorScheme colorScheme,
  }) {
    return ListTile(
      leading: Icon(icon, color: colorScheme.primary, size: 20),
      title: Text(
        title,
        style: AppTextStyles.bodyMedium(color: colorScheme.onSurface),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      // All catalog entities live under the Design Store section.
      onTap: () => Navigator.pop(context, 'store'),
    );
  }
}
