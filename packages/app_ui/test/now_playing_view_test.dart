import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/now_playing_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/ambient_backdrop.dart';
import 'package:app_ui/src/widgets/waveform_seekbar.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: true);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(data: theme, child: child),
  );
}

void main() {
  testWidgets(
    'uses WaveformSeekbar instead of Material Slider and toggles shuffle/repeat',
    (tester) async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(NowPlayingView(controller: controller)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WaveformSeekbar), findsOneWidget);
      expect(find.byKey(const Key('shuffle_button')), findsOneWidget);
      expect(find.byKey(const Key('repeat_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('shuffle_button')));
      await tester.pumpAndSettle();
      expect(controller.shuffleEnabled, isTrue);

      await tester.tap(find.byKey(const Key('repeat_button')));
      await tester.pumpAndSettle();
      expect(controller.repeatMode, RepeatMode.all);
    },
  );

  testWidgets('desktop width shows Lyrics and Queue tabs', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(NowPlayingView(controller: controller)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FTabs), findsOneWidget);
    expect(find.text('Lyrics'), findsOneWidget);
    expect(find.text('Queue'), findsOneWidget);

    await tester.tap(find.text('Queue'));
    await tester.pumpAndSettle();
    expect(find.text('Afterimage'), findsOneWidget);
  });

  testWidgets('long album and composer metadata does not overflow on compact width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController(
      tracks: [
        Track(
          id: 'long-1',
          title: 'Jaan Se Guzarte Hain (Extended Soundtrack Version)',
          artist: 'Shashwat Sachdev & Khan Saab',
          album: 'Dhurandhar The Revenge (Original Motion Picture Soundtrack)',
          composer: 'Shashwat Sachdev & Nusrat Fateh Ali Khan',
          genre: 'Bollywood, Indian Classical, Motion Picture Soundtrack',
          format: 'FLAC',
          sampleRate: 48000,
          bitrate: 1764,
          duration: const Duration(minutes: 5, seconds: 32),
        ),
      ],
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(NowPlayingView(controller: controller)),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Info'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Info'));
    await tester.pumpAndSettle();

    expect(
      find.text('Dhurandhar The Revenge (Original Motion Picture Soundtrack)'),
      findsWidgets,
    );
    expect(find.byType(AmbientBackdrop), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('NowPlayingView provides Start Radio, ReorderableListView queue, and Walkman specs card', (
    tester,
  ) async {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('start_radio_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('start_radio_button')));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.ensureVisible(find.text('Queue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Queue'));
    await tester.pumpAndSettle();
    expect(find.byType(ReorderableList), findsOneWidget);

    await tester.ensureVisible(find.text('Info'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Info'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Info'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('walkman_specs_card')), findsOneWidget);
  });

  testWidgets('NowPlayingView toggles remaining time and handles Esc to close', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var closed = false;
    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(
        NowPlayingView(
          controller: controller,
          onClose: () => closed = true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('PLAYING FROM'), findsOneWidget);
    expect(find.byKey(const Key('duration_toggle')), findsOneWidget);
    await tester.tap(find.byKey(const Key('duration_toggle')));
    await tester.pump();
    expect(find.textContaining('−'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(closed, isTrue);
  });

  testWidgets('NowPlayingView shows 4s Undo bar when removing a queue item', (
    tester,
  ) async {
    final controller = PlayerController();
    addTearDown(controller.dispose);
    final initialCount = controller.queue.length;

    await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('UP NEXT • LYRICS • SPECS'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Queue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Queue'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('remove_queue_0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('remove_queue_0')));
    await tester.pump();
    expect(controller.queue.length, initialCount - 1);
    expect(find.byKey(const Key('queue_undo_bar')), findsOneWidget);

    await tester.ensureVisible(find.text('Undo'));
    await tester.pump();
    await tester.tap(find.text('Undo'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.queue.length, initialCount);
    expect(find.byKey(const Key('queue_undo_bar')), findsNothing);
  });
}
