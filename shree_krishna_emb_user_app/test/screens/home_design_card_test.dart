import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb/bloc/wishlist/wishlist_cubit.dart';
import 'package:shree_krishna_emb/domain/entities/home_feed.dart';
import 'package:shree_krishna_emb/screens/home/widgets/section_renderer.dart';

/// Only the state is read when a card is built.
class _FakeWishlistCubit extends Cubit<WishlistState> implements WishlistCubit {
  _FakeWishlistCubit() : super(const WishlistState());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpRow(
  WidgetTester tester, {
  required double width,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: BlocProvider<WishlistCubit>(
        create: (_) => _FakeWishlistCubit(),
        child: Scaffold(
          body: SingleChildScrollView(
            child: SectionRenderer(
              section: const HomeSection(
                id: 'trending',
                type: HomeSectionType.designsHorizontal,
                title: 'Trending Designs',
                items: [
                  DesignItem(
                    id: 'a',
                    name: 'A very long design name that needs two full lines',
                    finalPrice: 51,
                    isFree: false,
                  ),
                  DesignItem(
                    id: 'b',
                    name: 'Top',
                    finalPrice: 51,
                    isFree: false,
                  ),
                ],
              ),
              onNavigate: (_) {},
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  for (final width in [320.0, 400.0, 700.0]) {
    testWidgets('design card image fills a portrait slot at ${width}px', (
      tester,
    ) async {
      await _pumpRow(tester, width: width);

      final images = find.byType(AppNetworkImage);
      expect(images, findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        // Same 4:5 slot on every card, whatever image or name it has.
        expect(tester.getSize(images.at(i)), const Size(160, 200));
        final image = tester.widget<AppNetworkImage>(images.at(i));
        expect(image.fit, BoxFit.cover);
        // Garment artwork starts at the neckline, so crop from the bottom.
        expect(image.alignment, Alignment.topCenter);
        // The card clips its own corners; the image must not round again.
        expect(image.borderRadius, BorderRadius.zero);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('two-line names fit at a large system font size', (tester) async {
    await _pumpRow(tester, width: 400, textScale: 1.5);
    expect(tester.takeException(), isNull);
  });
}
