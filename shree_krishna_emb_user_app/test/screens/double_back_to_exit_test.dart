import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb/localisations/app_localization.dart';
import 'package:shree_krishna_emb/widgets/double_back_to_exit.dart';

void main() {
  late int exitCalls;

  Future<void> pumpApp(WidgetTester tester) async {
    exitCalls = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') exitCalls++;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final navigatorKey = GlobalKey<NavigatorState>();
    AppSnackbar.setNavigatorKey(navigatorKey);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: const DoubleBackToExit(child: Scaffold(body: SizedBox())),
      ),
    );
  }

  testWidgets('first back shows the hint, second back exits', (tester) async {
    await pumpApp(tester);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exitCalls, 0);
    expect(
      find.text(AppLocalization.strings.pressBackAgainToExit),
      findsOneWidget,
    );

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exitCalls, 1);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('a late second back does not exit', (tester) async {
    await pumpApp(tester);

    await tester.binding.handlePopRoute();
    await tester.runAsync(
      () => Future<void>.delayed(
        DoubleBackToExit.exitWindow + const Duration(milliseconds: 100),
      ),
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exitCalls, 0);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });
}
