import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: false);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, inner) => FTheme(data: theme, child: inner!),
    home: child,
  );
}

void main() {
  group('GlassSurface golden', () {
    testWidgets('default GlassSurface matches golden', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const GlassSurface(
            child: SizedBox(
              width: 200,
              height: 100,
              child: Center(child: Text('Glass')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(GlassSurface),
        matchesGoldenFile('glass_surface_default.png'),
      );
    });

    testWidgets('GlassSurface liteMode matches golden', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const GlassSurface(
            liteMode: true,
            child: SizedBox(
              width: 200,
              height: 100,
              child: Center(child: Text('Lite')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(GlassSurface),
        matchesGoldenFile('glass_surface_lite_mode.png'),
      );
    });

    testWidgets('GlassSurface high blur matches golden', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const GlassSurface(
            blurSigma: 30.0,
            child: SizedBox(
              width: 200,
              height: 100,
              child: Center(child: Text('Blur')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(GlassSurface),
        matchesGoldenFile('glass_surface_high_blur.png'),
      );
    });

    testWidgets('GlassSurface compact width matches golden', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap(
          const GlassSurface(
            child: SizedBox(
              width: 200,
              height: 100,
              child: Center(child: Text('Compact')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(GlassSurface),
        matchesGoldenFile('glass_surface_compact.png'),
      );
    });

    testWidgets('GlassSurface expanded width matches golden', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap(
          const GlassSurface(
            child: SizedBox(
              width: 400,
              height: 200,
              child: Center(child: Text('Expanded')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(GlassSurface),
        matchesGoldenFile('glass_surface_expanded.png'),
      );
    });
  });
}
