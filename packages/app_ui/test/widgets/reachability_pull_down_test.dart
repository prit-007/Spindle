import 'package:app_ui/app_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  Widget wrap(Widget child) => Directionality(
        textDirection: TextDirection.ltr,
        child: FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: SizedBox(width: 390, height: 700, child: child),
        ),
      );

  Transform reachabilityTransform(WidgetTester tester) {
    return tester.widget<Transform>(
      find.byKey(const ValueKey('reachability_pull_transform')),
    );
  }

  testWidgets(
    'ReachabilityPullDown slides content down into thumb zone on overscroll',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrap(
          ReachabilityPullDown(
            child: ListView.builder(
              itemCount: 30,
              itemBuilder: (_, i) => SizedBox(
                height: 56,
                child: Text('Item $i'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pull down past top edge; this creates overscroll on clamping physics.
      final gesture = await tester.startGesture(const Offset(200, 200));
      await gesture.moveBy(const Offset(0, 160));
      await tester.pump();

      final t = reachabilityTransform(tester);
      expect(t.transform.getTranslation().y, greaterThan(20));

      await gesture.up();
      await tester.pumpAndSettle();

      final after = reachabilityTransform(tester);
      expect(after.transform.getTranslation().y, closeTo(0, 0.5));
    },
  );

  testWidgets(
    'ReachabilityPullDown restores content when scrolled back up',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrap(
          ReachabilityPullDown(
            child: ListView.builder(
              itemCount: 30,
              itemBuilder: (_, i) => SizedBox(height: 56, child: Text('Item $i')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(const Offset(200, 200));
      await gesture.moveBy(const Offset(0, 140));
      await tester.pump();
      expect(reachabilityTransform(tester).transform.getTranslation().y, greaterThan(10));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(reachabilityTransform(tester).transform.getTranslation().y, closeTo(0, 0.5));
    },
  );

  testWidgets(
    'ReachabilityPullDown is a no-op on wide screens (desktop)',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrap(
          ReachabilityPullDown(
            child: ListView.builder(
              itemCount: 20,
              itemBuilder: (_, i) => SizedBox(height: 40, child: Text('Item $i')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, 120));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('reachability_pull_transform')), findsNothing);
    },
  );
}
