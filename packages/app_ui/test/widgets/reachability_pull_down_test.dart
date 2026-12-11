import 'package:app_ui/app_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  Widget wrap(Widget child) => Directionality(
        textDirection: TextDirection.ltr,
        child: FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: child,
        ),
      );

  testWidgets(
    'ReachabilityPullDown slides content down into thumb zone on overscroll',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          ReachabilityPullDown(
            child: Column(
              children: [
                const Text('Header', key: Key('reach_header')),
                const SizedBox(height: 20),
                Expanded(
                  child: ListView.builder(
                    itemCount: 20,
                    itemBuilder: (_, i) => SizedBox(
                      height: 40,
                      child: Text('Item $i'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially header is at top
      expect(find.byKey(const Key('reach_header')), findsOneWidget);

      // Drag down past top edge to trigger reachability
      final scrollable = find.byType(ListView);
      await tester.drag(scrollable, const Offset(0, -120));
      await tester.pumpAndSettle();

      // Content should now be shifted down (reachability active)
      // Transform.translate should move content toward bottom half
      expect(find.byType(Transform), findsWidgets);
    },
  );

  testWidgets(
    'ReachabilityPullDown restores content when scrolled back up',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          ReachabilityPullDown(
            child: Column(
              children: [
                const Text('Header'),
                const SizedBox(height: 20),
                Expanded(
                  child: ListView.builder(
                    itemCount: 20,
                    itemBuilder: (_, i) => SizedBox(
                      height: 40,
                      child: Text('Item $i'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Trigger reachability
      await tester.drag(find.byType(ListView), const Offset(0, -120));
      await tester.pumpAndSettle();

      // Drag back up to restore
      await tester.drag(find.byType(ListView), const Offset(0, 120));
      await tester.pumpAndSettle();

      // Content should be back at top (no transform)
      expect(find.byType(Transform), findsNothing);
    },
  );

  testWidgets(
    'ReachabilityPullDown is a no-op on wide screens (desktop)',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;

      await tester.pumpWidget(
        wrap(
          ReachabilityPullDown(
            child: Column(
              children: [
                const Text('Header'),
                const SizedBox(height: 20),
                Expanded(
                  child: ListView.builder(
                    itemCount: 20,
                    itemBuilder: (_, i) => SizedBox(
                      height: 40,
                      child: Text('Item $i'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Drag down should NOT trigger reachability on wide screens
      await tester.drag(find.byType(ListView), const Offset(0, -120));
      await tester.pumpAndSettle();

      expect(find.byType(Transform), findsNothing);
    },
  );
}
