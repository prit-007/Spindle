import 'package:app_ui/src/widgets/section_morph_route.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';

Widget _wrap(Widget child) => Directionality(
      textDirection: TextDirection.ltr,
      child: FTheme(
        data: buildStudioDarkTheme(touch: true),
        child: child,
      ),
    );

void main() {
  testWidgets('SectionMorphRoute morphs from source rect and pops cleanly', (tester) async {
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
                      final rect = captureSourceRect(sourceKey.currentContext!);
                      Navigator.of(context).push(
                        SectionMorphRoute<void>(
                          sourceRect: rect,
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

    // Mid-transition: destination is visible but clipped to an intermediate rect.
    expect(find.text('DEST'), findsOneWidget);
    final positioned = tester.widgetList<Positioned>(find.byType(Positioned));
    final morphRect = positioned
        .map((p) => p)
        .where((p) => p.left != null && p.top != null && p.width != null && p.height != null)
        .map((p) => Rect.fromLTWH(p.left!, p.top!, p.width!, p.height!))
        .firstWhere((r) => r.width > 120 && r.width < 400);
    expect(morphRect.left, greaterThanOrEqualTo(0));
    expect(morphRect.top, greaterThanOrEqualTo(0));
    expect(morphRect.width, greaterThan(120));
    expect(morphRect.width, lessThan(400));
    expect(morphRect.height, greaterThan(80));
    expect(morphRect.height, lessThan(800));

    await tester.pumpAndSettle();
    expect(find.text('DEST'), findsOneWidget);

    // Pop and verify it returns cleanly.
    final nav = Navigator.of(tester.element(find.text('DEST')));
    nav.pop();
    await tester.pumpAndSettle();
    expect(find.text('DEST'), findsNothing);
  });
}
