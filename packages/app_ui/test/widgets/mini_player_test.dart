import 'package:app_ui/app_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  Widget wrap(Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(data: buildStudioDarkTheme(touch: true), child: child),
  );

  testWidgets('MiniPlayer is hidden when currentTrack is null', (tester) async {
    final controller = PlayerController(
      tracks: const [],
      libraryTracks: const [],
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(wrap(MiniPlayer(controller: controller)));
    expect(find.byKey(const Key('mini_player')), findsNothing);
    expect(find.byKey(const Key('desktop_player_bar')), findsNothing);
  });

  testWidgets(
    'Mobile MiniPlayer supports tap, swipe up, and swipe left/right',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      var openedCount = 0;
      await tester.pumpWidget(
        wrap(
          Align(
            alignment: Alignment.bottomCenter,
            child: MiniPlayer(
              controller: controller,
              onOpenNowPlaying: (_) => openedCount++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('mini_player')), findsOneWidget);
      expect(find.byKey(const Key('mini_player_play_pause')), findsOneWidget);
      expect(find.byKey(const Key('mini_player_next')), findsOneWidget);

      await tester.tap(find.byKey(const Key('mini_player_info')));
      expect(openedCount, 1);

      await tester.fling(
        find.byKey(const Key('mini_player')),
        const Offset(0, -120),
        1000,
      );
      expect(openedCount, 2);

      final initialId = controller.currentTrack!.id;
      await tester.fling(
        find.byKey(const Key('mini_player')),
        const Offset(-160, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(controller.currentTrack!.id, isNot(initialId));

      await tester.fling(
        find.byKey(const Key('mini_player')),
        const Offset(160, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(controller.currentTrack!.id, initialId);
    },
  );

  testWidgets('Desktop MiniPlayer bar renders at 1024px', (tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(wrap(MiniPlayer(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('desktop_player_bar')), findsOneWidget);
  });
}
