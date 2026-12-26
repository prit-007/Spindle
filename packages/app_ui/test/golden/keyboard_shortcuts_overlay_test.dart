import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

Widget _shortcutWrap(Widget child, {bool touch = true}) {
  final theme = buildStudioDarkTheme(touch: touch);
  return WidgetsApp(
    color: const Color(0xFF090A0D),
    builder: (context, _) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.0)),
      child: FTheme(data: theme, child: child),
    ),
  );
}

void main() {
  group('KeyboardShortcutsOverlay golden', () {
    testWidgets('compact shows grouped shortcuts', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _shortcutWrap(const KeyboardShortcutsOverlay(), touch: true),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(KeyboardShortcutsOverlay),
        matchesGoldenFile('../goldens/shortcuts_overlay_compact.png'),
      );
    });

    testWidgets('expanded shows grouped shortcuts', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _shortcutWrap(const KeyboardShortcutsOverlay(), touch: false),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(KeyboardShortcutsOverlay),
        matchesGoldenFile('../goldens/shortcuts_overlay_expanded.png'),
      );
    });
  });
}
