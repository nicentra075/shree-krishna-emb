import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb/bloc/platform_config/platform_config_cubit.dart';
import 'package:shree_krishna_emb/data/datasources/firebase_platform_config_datasource.dart';
import 'package:shree_krishna_emb/screens/catalog/image_viewer_screen.dart';

bool _zoom(Map<String, dynamic> json) => PlatformConfigState(
  config: PlatformConfig(
    settings: PlatformSettingsModel.fromFirebaseJson(json),
    paymentTestMode: true,
    activeRazorpayKeyId: '',
  ),
).zoomBeforePurchase;

void main() {
  test('zoom before purchase is off unless the admin turned it on', () {
    expect(const PlatformConfigState().zoomBeforePurchase, isFalse);
    expect(_zoom({}), isFalse);
    expect(_zoom({'zoomBeforePurchase': true}), isTrue);
  });

  for (final allowed in [true, false]) {
    testWidgets('viewer zoom allowed: $allowed', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ImageViewerScreen(images: const [''], allowZoom: allowed),
        ),
      );
      expect(
        find.byType(InteractiveViewer),
        allowed ? findsOneWidget : findsNothing,
      );
    });
  }
}
