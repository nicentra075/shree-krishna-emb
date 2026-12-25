import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shree_krishna_emb_admin/bloc/admin_auth/admin_auth_bloc.dart';
import 'package:shree_krishna_emb_admin/screens/login/admin_login_screen.dart';
import 'package:shree_krishna_emb_admin/screens/login/forgot_password_screen.dart';
import 'package:shree_krishna_emb_admin/theme/app_theme.dart';

import '../helpers/admin_app_harness.dart';

/// Opens every section, tab and main dialog at common screen sizes. Flutter
/// reports a layout overflow as an exception, which fails the test.
void main() {
  setUpAll(loadAppFonts);
  tearDown(GetIt.instance.reset);

  Future<void> tapAndCheck(WidgetTester t, Finder f, String what) async {
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await settle(t);
    expect(t.takeException(), isNull, reason: what);
  }

  Future<void> closeDialog(WidgetTester t, String what) async {
    expect(find.byType(Dialog), findsWidgets, reason: what);
    Navigator.of(t.element(find.byType(Dialog).first)).pop();
    await settle(t);
    expect(t.takeException(), isNull, reason: what);
  }

  const sections = {
    'dashboard': Icons.dashboard_outlined,
    'design store': Icons.store_outlined,
    'media': Icons.photo_library_outlined,
    'users': Icons.people_outline,
    'transactions': Icons.swap_horiz,
    'payouts': Icons.account_balance_wallet,
    'reports': Icons.assessment_outlined,
    'notifications': Icons.notifications_outlined,
    'settings': Icons.settings_outlined,
  };

  const cases = [
    (Size(320, 568), false, 'en_US'),
    (Size(360, 740), true, 'hi_IN'),
    (Size(393, 852), false, 'hi_IN'),
    (Size(393, 852), true, 'en_US'),
    (Size(852, 393), false, 'en_US'),
    (Size(800, 1100), false, 'en_US'),
    (Size(1280, 800), false, 'hi_IN'),
  ];

  for (final (size, dark, locale) in cases) {
    final label =
        '${size.width.toInt()}x${size.height.toInt()} '
        '${dark ? 'dark' : 'light'} $locale';
    final isPhone = size.shortestSide < 480;

    testWidgets('all sections fit at $label', (t) async {
      await t.runAsync(() => registerFakeAdminServices(locale: locale));
      if (isPhone) {
        // A notch, on the short edge when the phone is held upright.
        const padding = FakeViewPadding(top: 47, bottom: 28);
        const sideways = FakeViewPadding(left: 47, right: 47, bottom: 20);
        t.view.padding = size.width > size.height ? sideways : padding;
      }
      await pumpAdminPanel(t, size: size, dark: dark);
      expect(t.takeException(), isNull, reason: 'first screen');

      for (final MapEntry(key: name, value: icon) in sections.entries) {
        if (name != 'dashboard') await openSection(t, icon);
        expect(t.takeException(), isNull, reason: name);
        final tabs = find.byType(Tab).evaluate().length;
        for (var i = 1; i < tabs; i++) {
          await tapAndCheck(t, find.byType(Tab).at(i), '$name tab $i');
        }
      }
      expect(find.byIcon(Icons.menu), isPhone ? findsOneWidget : findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    });
  }

  for (final size in const [Size(320, 568), Size(393, 852)]) {
    final width = size.width.toInt();

    testWidgets('dialogs fit at ${width}px', (t) async {
      await t.runAsync(registerFakeAdminServices);
      await pumpAdminPanel(t, size: size);

      await openSection(t, Icons.swap_horiz);
      final order = find.textContaining('Meenakshi').first;
      await tapAndCheck(t, order, 'order');
      await closeDialog(t, 'order');

      await openSection(t, Icons.people_outline);
      await tapAndCheck(t, find.text('View').first, 'user details');
      await closeDialog(t, 'user details');
      await tapAndCheck(t, find.text('Edit').first, 'edit user');
      await closeDialog(t, 'edit user');
      await tapAndCheck(t, find.byTooltip('Add User'), 'add user');
      await closeDialog(t, 'add user');

      await openSection(t, Icons.store_outlined);
      await tapAndCheck(t, find.text('Add Section'), 'add section');
      await closeDialog(t, 'add section');
      for (final (i, button) in const [
        (1, 'Add Design'),
        (2, 'Add Category'),
        (3, 'Add Collection'),
      ]) {
        await tapAndCheck(t, find.byType(Tab).at(i), 'tab $i');
        await tapAndCheck(t, find.text(button), button);
        await closeDialog(t, button);
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    });

    testWidgets('sign-in screens fit at ${width}px', (t) async {
      await t.runAsync(registerFakeAdminServices);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final screen in const [AdminLoginScreen(), ForgotPasswordScreen()]) {
        await t.pumpWidget(
          BlocProvider<AdminAuthBloc>.value(
            value: GetIt.instance(),
            child: MaterialApp(theme: AppTheme.lightTheme, home: screen),
          ),
        );
        await settle(t);
        expect(t.takeException(), isNull, reason: '$screen');
        await t.pumpWidget(const SizedBox());
      }
      await t.pump(const Duration(seconds: 10));
    });
  }
}
