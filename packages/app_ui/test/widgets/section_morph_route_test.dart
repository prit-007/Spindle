import 'package:app_ui/src/widgets/section_morph_route.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';

Widget _wrap(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: FTheme(data: buildStudioDarkTheme(touch: true), child: child),
);

void main() {
  test('SectionMorphRoute is opaque and non-dismissible', () {
    final route = SectionMorphRoute<void>(
      destinationBuilder: (_) => const SizedBox.shrink(),
    );

    expect(route.opaque, isTrue);
    expect(route.barrierDismissible, isFalse);
    expect(route.maintainState, isTrue);
  });

  testWidgets(
    'SectionMorphRoute fades + slides the destination without a full-screen '
    'ClipRRect or OverflowBox, and pops cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final sourceKey = GlobalKey();
      await tester.pumpWidget(
        _wrap(
          Navigator(
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (context, _, _) => Stack(
                children: [
                  Positioned(
                    left: 20,
                    top: 100,
                    width: 120,
                    height: 80,
                    child: GestureDetector(
                      key: sourceKey,
                      onTap: () {
                        Navigator.of(context).push(
                          SectionMorphRoute<void>(
                            destinationBuilder: (_) => const ColoredBox(
                              color: Color(0xFF111111),
                              child: Center(child: Text('DEST')),
                            ),
                          ),
                        );
                      },
                      child: const ColoredBox(
                        color: Color(0xFF334455),
                        child: SizedBox.expand(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(sourceKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      // Mid-transition: the destination is present but composited with a
      // transform + opacity only. A per-frame ClipRRect/OverflowBox would
      // allocate an offscreen saveLayer on every frame of the animation.
      expect(find.text('DEST'), findsOneWidget);
      expect(
        find.byType(ClipRRect),
        findsNothing,
        reason: 'the route must not clip with a dynamic full-screen ClipRRect',
      );
      expect(
        find.byType(OverflowBox),
        findsNothing,
        reason:
            'the destination must not be re-laid-out through an OverflowBox',
      );

      final fade = tester.widget<FadeTransition>(find.byType(FadeTransition));
      expect(fade.opacity.value, greaterThan(0.0));
      expect(fade.opacity.value, lessThan(1.0));

      final slide = tester.widget<SlideTransition>(
        find.byType(SlideTransition),
      );
      expect(slide.position.value.dy, greaterThan(0.0));
      expect(slide.position.value.dy, lessThan(0.06));

      await tester.pumpAndSettle();
      expect(find.text('DEST'), findsOneWidget);
      expect(
        tester
            .widget<FadeTransition>(find.byType(FadeTransition))
            .opacity
            .value,
        1.0,
      );
      expect(
        tester
            .widget<SlideTransition>(find.byType(SlideTransition))
            .position
            .value,
        Offset.zero,
      );

      // Pop: the destination stays mounted through the reverse animation and
      // is removed only when it finishes.
      final nav = Navigator.of(tester.element(find.text('DEST')));
      nav.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('DEST'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('DEST'), findsNothing);
    },
  );
}
