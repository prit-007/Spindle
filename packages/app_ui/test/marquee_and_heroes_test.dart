import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/home_view.dart';
import 'package:app_ui/src/screens/search_view.dart';
import 'package:app_ui/src/shell/adaptive_shell.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/marquee_text.dart';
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
  testWidgets('MarqueeText uses scrolling marquee only when overflowing', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const Center(
          child: SizedBox(
            width: 120,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MarqueeText('Short'),
                MarqueeText(
                  'A Very Long Song Title That Definitely Overflows 120px',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Short text fits without OverflowBox; long text mounts OverflowBox marquee.
    expect(find.byType(OverflowBox), findsOneWidget);
  });

  testWidgets(
    'All main screens render their GlassSurface hero banners cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(420, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(HomeView(controller: controller, onOpenAlbum: (_, _, [_]) {})),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_shuffle_all_btn')), findsOneWidget);

      await tester.pumpWidget(_wrap(LibraryView(controller: controller)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('library_hero_banner')), findsOneWidget);

      await tester.pumpWidget(_wrap(SearchView(controller: controller)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search_hero_banner')), findsOneWidget);

      await tester.pumpWidget(_wrap(PluginsView(controller: controller)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('plugins_pipeline_banner')), findsOneWidget);

      await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_hero_banner')), findsOneWidget);
    },
  );

  testWidgets(
    'GlassSurface renders solid elevated DecoratedBox with zero BackdropFilter',
    (tester) async {
      await tester.pumpWidget(_wrap(const GlassSurface(child: Text('Solid'))));
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(DecoratedBox), findsWidgets);

      await tester.pumpWidget(
        _wrap(const GlassSurface(liteMode: true, child: Text('Lite'))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);
    },
  );

  testWidgets(
    'Immersive UI: shell ambient wash, home spotlight play, and focus lyrics toggle',
    (tester) async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      // 1. AdaptiveShell renders the lightweight global ambient wash.
      await tester.pumpWidget(_wrap(AdaptiveShell(controller: controller)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('shell_ambient_wash')), findsOneWidget);

      // 2. HomeView renders Shuffle All button and starts playback.
      await tester.pumpWidget(
        _wrap(HomeView(controller: controller, onOpenAlbum: (_, _, [_]) {})),
      );
      await tester.pump(const Duration(milliseconds: 200));
      final shuffleBtn = find.byKey(const Key('home_shuffle_all_btn'));
      expect(shuffleBtn, findsOneWidget);
      await tester.tap(shuffleBtn);
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.currentTrack, isNotNull);

      // 3. NowPlayingView desktop lyrics panel toggles immersive Focus mode.
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(const Key('np_toggle_lyrics')));
      await tester.pump(const Duration(milliseconds: 200));
      final focusBtn = find.byKey(const Key('immersive_lyrics_toggle'));
      expect(focusBtn, findsOneWidget);
      expect(find.text('Focus'), findsOneWidget);
      await tester.tap(focusBtn);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Exit Focus'), findsOneWidget);
    },
  );
}
