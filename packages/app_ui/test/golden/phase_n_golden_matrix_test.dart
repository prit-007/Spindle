import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/home_view.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

Widget _goldenWrap(
  Widget child, {
  bool touch = true,
  double textScale = 1.0,
  bool disableAnimations = false,
}) {
  final theme = buildStudioDarkTheme(touch: touch);
  return WidgetsApp(
    color: const Color(0xFF090A0D),
    builder: (context, _) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: disableAnimations,
      ),
      child: FTheme(data: theme, child: child),
    ),
  );
}

void main() {
  final tracks = [
    const Track(
      id: 'g1',
      title: 'કેસરિયા તેરા',
      artist: 'Arijit Singh',
      album: 'Brahmastra',
      format: 'FLAC',
      duration: Duration(minutes: 4),
    ),
    const Track(
      id: 'g2',
      title: 'Night Drive',
      artist: 'Aurora',
      album: 'Synth',
      format: 'MP3',
      duration: Duration(minutes: 3),
    ),
  ];

  testWidgets('N1: Golden matrix - 360dp portrait Home & NowPlaying', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController(libraryTracks: tracks);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _goldenWrap(
        HomeView(controller: controller, onOpenAlbum: (_, _, [_]) {}),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(HomeView),
      matchesGoldenFile('../goldens/n1_home_360dp.png'),
    );

    await tester.pumpWidget(
      _goldenWrap(NowPlayingView(controller: controller)),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(NowPlayingView),
      matchesGoldenFile('../goldens/n1_now_playing_360dp.png'),
    );
  });

  testWidgets(
    'N1: Golden matrix - 1280dp split-pane, 200% text scale, reduce-motion',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: tracks);
      controller.setReduceMotion(true);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _goldenWrap(
          LibraryView(controller: controller),
          touch: false,
          textScale: 2.0,
          disableAnimations: true,
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LibraryView),
        matchesGoldenFile('../goldens/n1_library_1280dp_200pct.png'),
      );
    },
  );
}
