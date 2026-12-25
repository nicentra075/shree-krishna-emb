import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart'
    hide CategoryModel, DesignModel, Failure;
import 'package:shree_krishna_emb_admin/bloc/admin_auth/admin_auth_bloc.dart';
import 'package:shree_krishna_emb_admin/bloc/admin_auth/password_reset_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/dashboard/dashboard_stats_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/categories_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/collections_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/designs_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/home_layout_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/media/media_manager_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/notifications/admin_notifications_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/notifications/broadcast_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/payouts/payouts_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/platform_config/platform_config_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/reports/reports_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/settings/notification_settings_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/transactions/orders_cubit.dart';
import 'package:shree_krishna_emb_admin/core/errors/failures.dart';
import 'package:shree_krishna_emb_admin/data/datasources/firebase_dashboard_stats_datasource.dart';
import 'package:shree_krishna_emb_admin/data/datasources/firebase_image_storage_datasource.dart';
import 'package:shree_krishna_emb_admin/data/datasources/firebase_payouts_datasource.dart';
import 'package:shree_krishna_emb_admin/data/datasources/firebase_platform_config_datasource.dart';
import 'package:shree_krishna_emb_admin/data/datasources/firebase_reports_datasource.dart';
import 'package:shree_krishna_emb_admin/data/models/category_model.dart';
import 'package:shree_krishna_emb_admin/data/models/collection_model.dart';
import 'package:shree_krishna_emb_admin/data/models/design_file_asset_model.dart';
import 'package:shree_krishna_emb_admin/data/models/design_model.dart';
import 'package:shree_krishna_emb_admin/data/models/home_feed_config_model.dart';
import 'package:shree_krishna_emb_admin/data/models/media_asset_model.dart';
import 'package:shree_krishna_emb_admin/data/models/user_list_item_model.dart';
import 'package:shree_krishna_emb_admin/data/services/broadcast_service.dart';
import 'package:shree_krishna_emb_admin/domain/entities/home_section.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/admin_auth_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/admin_notifications_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/catalog_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/dashboard_stats_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/design_file_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/home_config_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/media_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/notification_settings_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/orders_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/payouts_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/platform_config_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/reports_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/user_list_repository.dart';
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';
import 'package:shree_krishna_emb_admin/screens/dashboard/admin_dashboard_screen.dart';
import 'package:shree_krishna_emb_admin/theme/app_theme.dart';

/// Runs the signed-in admin panel against in-memory repositories, so layout
/// can be checked at any screen size without Firebase.
final _day = DateTime(2026, 3, 14, 10, 30);

mixin _Fake {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Auth with _Fake implements AdminAuthRepository {
  @override
  Future<Either<Failure, AdminAuthSuccess?>> checkAuthStatus() async =>
      const Right(
        AdminAuthSuccess(
          adminId: 'a1',
          email: 'a@example.com',
          name: 'Alexandra Montgomery',
          role: 'admin',
        ),
      );
}

class _Stats with _Fake implements DashboardStatsRepository {
  @override
  Future<Either<Failure, DashboardStats>> getStats({
    int chartDays = 7,
    String? authorUid,
  }) async => Right(
    DashboardStats(
      totalUsers: 12840,
      totalDesigners: 36,
      activeDesigns: 1180,
      pendingDesigns: 4,
      totalOrders: 5312,
      ordersToday: 27,
      revenueToday: 48250,
      revenue7d: 312400,
      revenueTotal: 12579700,
      dailyRevenue: [
        for (var i = 0; i < 7; i++)
          DailyRevenuePoint(
            day: _day.add(Duration(days: i)),
            revenue: [12, 40, 22, 65, 48, 80, 45][i] * 1000,
            orders: i,
          ),
      ],
    ),
  );
}

class _Catalog with _Fake implements CatalogRepository {
  @override
  Future<Either<Failure, List<DesignModel>>> getDesigns({
    String? collectionId,
    String? categoryId,
    String? status,
    String? searchQuery,
    Object? sort,
    bool forceRefresh = false,
    String? authorId,
  }) async => Right([
    for (var i = 0; i < 120; i++)
      DesignModel(
        id: 'd$i',
        name: i.isEven ? 'Bridal Lehenga Peacock Border $i' : 'Butta $i',
        code: 'SK-10$i',
        price: 1499,
        finalPrice: 1299,
        authorName: 'Shree Krishna Embroidery',
        status: i % 3 == 0 ? 'inactive' : 'active',
        createdAt: _day,
      ),
  ]);

  @override
  Future<Either<Failure, List<CollectionModel>>> getCollections({
    bool forceRefresh = false,
  }) async => Right([
    for (var i = 0; i < 30; i++)
      CollectionModel(
        id: 'collection-bridal-$i',
        name: 'Bridal Wedding Collection $i',
        isActive: i != 1,
        createdAt: _day,
      ),
  ]);

  @override
  Future<Either<Failure, List<CategoryModel>>> getCategories({
    String? collectionId,
    bool forceRefresh = false,
  }) async => Right([
    for (var i = 0; i < 30; i++)
      CategoryModel(
        id: 'category-necklines-$i',
        collectionId: 'collection-bridal-0',
        name: 'Designer Necklines $i',
        isActive: i != 1,
        createdAt: _day,
      ),
  ]);
}

class _Home with _Fake implements HomeConfigRepository {
  @override
  Future<Either<Failure, HomeFeedConfig>> read() async => Right(
    HomeFeedConfig(
      sections: [
        for (final t in HomeSectionType.values)
          HomeSectionConfig(
            id: t.name,
            type: t,
            title: 'New Trending Designs',
            enabled: t != HomeSectionType.recentlyViewed,
          ),
      ],
    ),
  );
}

class _Media with _Fake implements MediaRepository {
  @override
  Future<Either<Never, List<MediaAssetModel>>> list() async => Right([
    for (var i = 0; i < 60; i++)
      MediaAssetModel(
        id: 'm$i',
        name: 'peacock_border_final_$i.png',
        url: '',
        path: 'media/$i.png',
        createdAt: _day,
      ),
  ]);
}

class _Files with _Fake implements DesignFileRepository {
  @override
  Future<Either<Never, List<DesignFileAssetModel>>> list() async =>
      const Right([]);
}

class _Orders with _Fake implements OrdersRepository {
  @override
  Future<Either<Failure, OrdersPage>> getOrders({
    required int page,
    required int pageSize,
    String? statusFilter,
    DateTime? start,
    DateTime? end,
    String? search,
    bool forceRefresh = false,
    String? ownerUid,
  }) async => Right(
    OrdersPage(
      totalCount: 1200,
      orders: [
        for (final s in OrderStatus.values)
          OrderModel(
            id: 'order-${s.name}-aB3dE5fG7h',
            userId: 'u1',
            buyerName: 'Meenakshi Subramaniam Iyer',
            buyerEmail: 'meenakshi@example.com',
            items: const [
              OrderItemModel(
                designId: 'd1',
                title: 'Bridal Lehenga Peacock Border',
                price: 124999,
                categoryName: 'Designer Necklines',
              ),
            ],
            itemsSubtotal: 124999,
            platformFee: 1200,
            gstAmount: 2200,
            totalAmount: 128399,
            status: s,
            paymentMode: 'test',
            razorpayPaymentId: s == OrderStatus.paid
                ? 'pay_Rk29xQm7LtVb41'
                : null,
            invoiceNumber: s == OrderStatus.paid ? 'TEST-SKE-2026-00042' : null,
            paidAt: s == OrderStatus.paid ? _day : null,
            createdAt: _day,
          ),
      ],
    ),
  );
}

class _Reports with _Fake implements ReportsRepository {
  @override
  Future<Either<Failure, ReportSummary>> getReport({
    required DateTime start,
    required DateTime end,
    bool forceRefresh = false,
    String? ownerUid,
  }) async {
    final rows = [
      for (var i = 0; i < 5; i++)
        RankedRow(
          id: '$i',
          label: 'Bridal Lehenga Peacock Border $i',
          unitsSold: 1240 - i,
          revenue: 1249990 - i,
        ),
    ];
    return Right(
      ReportSummary(
        totalSales: 12579700,
        paidOrders: 5312,
        averageOrderValue: 2368,
        newUsers: 840,
        topDesigns: rows,
        topCategories: rows,
      ),
    );
  }
}

class _Payouts with _Fake implements PayoutsRepository {
  @override
  Future<Either<Failure, List<DesignerEarnings>>> getEarnings({
    bool forceRefresh = false,
    String? ownerUid,
  }) async => Right([
    for (var i = 0; i < 12; i++)
      DesignerEarnings(
        designerId: '$i',
        designerName: 'Shree Krishna Embroidery Studio $i',
        amountOwed: 1249990,
        grossSales: 1399990,
        unitsSold: 1240,
      ),
  ]);
}

class _Config with _Fake implements PlatformConfigRepository {
  @override
  Future<Either<Failure, PlatformConfig>> getConfig() async =>
      const Right(PlatformConfig(settings: PlatformSettingsModel()));
}

class _NotificationSettings
    with _Fake
    implements NotificationSettingsRepository {
  @override
  Future<Either<Never, NotificationSettingsModel>> load() async =>
      const Right(NotificationSettingsModel());
}

class _Notifications with _Fake implements AdminNotificationsRepository {
  @override
  Stream<List<AppNotificationModel>> watch(String adminUid) => Stream.value([
    for (var i = 0; i < 12; i++)
      AppNotificationModel(
        id: '$i',
        type: AppNotificationType.values[i % 3],
        title: 'New purchase by Meenakshi Subramaniam',
        body: 'Bridal Lehenga Peacock Border was purchased for ₹1,24,999.',
        read: i > 2,
        createdAt: _day,
      ),
  ]);
}

class _Users with _Fake implements UserListRepository {
  @override
  Future<Either<Failure, int>> getUserCount({
    String? searchQuery,
    String? roleFilter,
    bool forceRefresh = false,
  }) async => const Right(120);

  @override
  Future<Either<Failure, List<UserListItemModel>>> getUsers({
    required int page,
    required int pageSize,
    String? searchQuery,
    String? roleFilter,
    bool forceRefresh = false,
  }) async => Right([
    for (var i = 0; i < 25; i++)
      UserListItemModel(
        id: 'u$i',
        userId: 'USR-000$i',
        name: 'Meenakshi Subramaniam Iyer',
        email: 'meenakshi.subramaniam.iyer@example.com',
        role: ['user', 'designer', 'admin'][i % 3],
        isActive: i != 1,
        createdAt: _day,
      ),
  ]);
}

class _Broadcast with _Fake implements BroadcastService {}

class _Storage with _Fake implements ImageStorageDataSource {}

/// Loads the fonts Flutter ships with, so text is as wide as on a device.
Future<void> loadAppFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('$dir/$name').readAsBytes());
  for (final family in ['Roboto', 'Manrope', 'Plus Jakarta Sans']) {
    final loader = FontLoader(family);
    for (final weight in ['Regular', 'Medium', 'Bold', 'Black']) {
      loader.addFont(read('Roboto-$weight.ttf'));
    }
    await loader.load();
  }
  await (FontLoader(
    'MaterialIcons',
  )..addFont(read('MaterialIcons-Regular.otf'))).load();
}

Future<void> registerFakeAdminServices({String locale = 'en_US'}) async {
  SharedPreferences.setMockInitialValues({'app_locale': locale});
  final prefs = await SharedPreferences.getInstance();
  await AppLocalization.initialize(prefs);
  final catalog = _Catalog();
  final storage = _Storage();
  final auth = AdminAuthBloc(repository: _Auth())
    ..add(const AdminCheckAuthStatusEvent());
  await auth.stream.firstWhere((s) => s is AdminAuthAuthenticated);
  GetIt.instance
    ..registerSingleton(ThemeCubit(prefs))
    ..registerSingleton<AdminAuthBloc>(auth)
    ..registerSingleton<UserListRepository>(_Users())
    ..registerSingleton(AdminNotificationsCubit(repository: _Notifications()))
    ..registerFactory(() => DashboardStatsCubit(repository: _Stats()))
    ..registerFactory(
      () => DesignsCubit(repository: catalog, imageStorage: storage),
    )
    ..registerFactory(
      () => CollectionsCubit(repository: catalog, imageStorage: storage),
    )
    ..registerFactory(
      () => CategoriesCubit(repository: catalog, imageStorage: storage),
    )
    ..registerFactory(() => HomeLayoutCubit(repository: _Home()))
    ..registerFactory(
      () => MediaManagerCubit(
        media: _Media(),
        files: _Files(),
        catalog: catalog,
        home: _Home(),
      ),
    )
    ..registerFactory(() => OrdersCubit(repository: _Orders()))
    ..registerFactory(() => ReportsCubit(repository: _Reports()))
    ..registerFactory(() => PayoutsCubit(repository: _Payouts()))
    ..registerFactory(() => PlatformConfigCubit(repository: _Config()))
    ..registerFactory(
      () => NotificationSettingsCubit(repository: _NotificationSettings()),
    )
    ..registerFactory(() => BroadcastCubit(service: _Broadcast()))
    ..registerFactory(() => PasswordResetCubit(repository: _Auth()));
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> pumpAdminPanel(
  WidgetTester t, {
  required Size size,
  bool dark = false,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider<AdminAuthBloc>.value(value: GetIt.instance()),
        BlocProvider<ThemeCubit>.value(value: GetIt.instance()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        home: const AdminDashboardScreen(),
      ),
    ),
  );
  await settle(t);
}

/// Opens a section from the sidebar, or from the drawer on phones.
Future<void> openSection(WidgetTester t, IconData icon) async {
  final menu = find.byIcon(Icons.menu);
  if (menu.evaluate().isNotEmpty) {
    await t.tap(menu);
    await settle(t);
  }
  final item = find.descendant(
    of: find.byKey(const ValueKey('admin-sidebar')),
    matching: find.byIcon(icon),
  );
  await t.ensureVisible(item);
  await t.tap(item);
  await settle(t);
}
