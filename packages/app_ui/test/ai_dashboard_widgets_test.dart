import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:local_ai/local_ai.dart';

void main() {
  testWidgets('ListeningSparkline renders non-empty and empty series cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: const [
            ListeningSparkline(
              values: [12, 24, 18, 42, 30, 55],
              accentColor: Color(0xFF009688),
            ),
            ListeningSparkline(values: [], accentColor: Color(0xFF009688)),
          ],
        ),
      ),
    );
    expect(find.byType(ListeningSparkline), findsNWidgets(2));
  });

  testWidgets('HomeView mood pills and Listening Pulse card work', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tracks = [
      ...PlayerController.demoLibrary,
      for (var i = 0; i < 15; i++)
        Track(
          id: 'extra_$i',
          title: 'Extra $i',
          artist: 'Artist $i',
          album: 'Extra Album ${i % 3}',
          duration: const Duration(minutes: 3),
        ),
    ];
    final controller = PlayerController(
      libraryTracks: tracks,
      onLoadLayoutConfig: (screenId) async {
        final defaults = LayoutConfig.defaults();
        return defaults.copyWith(
          homeSections: {
            ...defaults.homeSections,
            'listening_pulse': defaults.homeSections['listening_pulse']!
                .copyWith(visible: true),
          },
        );
      },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Mixes'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Mixes'), findsOneWidget);
    expect(find.byKey(const Key('mood_pill_focus')), findsOneWidget);

    await tester.tap(find.byKey(const Key('mood_pill_focus')));
    await tester.pumpAndSettle();

    expect(controller.homeMoodFilter, MoodFilter.focus);
    expect(find.byKey(const Key('home_mood_row')), findsOneWidget);
  });

  testWidgets('CommandPaletteDialog opens on Ctrl+K and runs sleep timer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tracks = [
      ...PlayerController.demoLibrary,
      for (var i = 0; i < 15; i++)
        Track(
          id: 'extra_$i',
          title: 'Extra $i',
          artist: 'Artist $i',
          album: 'Extra Album ${i % 3}',
          duration: const Duration(minutes: 3),
        ),
    ];
    final controller = PlayerController(
      libraryTracks: tracks,
      onLoadLayoutConfig: (screenId) async {
        final defaults = LayoutConfig.defaults();
        return defaults.copyWith(
          homeSections: {
            ...defaults.homeSections,
            'listening_pulse': defaults.homeSections['listening_pulse']!
                .copyWith(visible: true),
          },
        );
      },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(find.byType(CommandPaletteDialog), findsOneWidget);
    expect(find.text('Set 30m Sleep Timer'), findsOneWidget);

    await tester.tap(find.text('Set 30m Sleep Timer'));
    await tester.pumpAndSettle();

    expect(find.byType(CommandPaletteDialog), findsNothing);
    expect(controller.sleepTimerRemaining, isNotNull);
    controller.cancelSleepTimer();
  });

  testWidgets('NowPlayingView Sleep pill and AI Co-Pilot work', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tracks = [
      ...PlayerController.demoLibrary,
      for (var i = 0; i < 15; i++)
        Track(
          id: 'extra_$i',
          title: 'Extra $i',
          artist: 'Artist $i',
          album: 'Extra Album ${i % 3}',
          duration: const Duration(minutes: 3),
        ),
    ];
    final controller = PlayerController(
      libraryTracks: tracks,
      onLoadLayoutConfig: (screenId) async {
        final defaults = LayoutConfig.defaults();
        return defaults.copyWith(
          homeSections: {
            ...defaults.homeSections,
            'listening_pulse': defaults.homeSections['listening_pulse']!
                .copyWith(visible: true),
          },
        );
      },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: NowPlayingView(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final sleepPill = find.byKey(const Key('sleep_timer_pill'));
    expect(sleepPill, findsOneWidget);
    await tester.ensureVisible(sleepPill);
    await tester.tap(sleepPill);
    await tester.pumpAndSettle();
    expect(
      controller.sleepTimerRemaining,
      greaterThan(const Duration(minutes: 14)),
    );

    // Switch to Queue tab on desktop Now Playing and test AI Co-Pilot.
    await tester.tap(find.text('Queue'));
    await tester.pumpAndSettle();

    final suggestBtn = find.byKey(const Key('suggest_better_songs_btn'));
    expect(suggestBtn, findsOneWidget);
    await tester.tap(suggestBtn);
    await tester.pumpAndSettle();

    // Switch to Info tab and verify AI Sonic Intelligence + More Like This.
    await tester.tap(find.text('Info'));
    await tester.pumpAndSettle();
    expect(find.text('AI SONIC INTELLIGENCE'), findsOneWidget);
    expect(
      find.byKey(const Key('now_playing_similar_radio_button')),
      findsOneWidget,
    );

    controller.cancelSleepTimer();
  });

  testWidgets('SettingsView discloses ONNX + DSP + LocalAiTrainer stack', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tracks = [
      ...PlayerController.demoLibrary,
      for (var i = 0; i < 15; i++)
        Track(
          id: 'extra_$i',
          title: 'Extra $i',
          artist: 'Artist $i',
          album: 'Extra Album ${i % 3}',
          duration: const Duration(minutes: 3),
        ),
    ];
    final controller = PlayerController(
      libraryTracks: tracks,
      onLoadLayoutConfig: (screenId) async {
        final defaults = LayoutConfig.defaults();
        return defaults.copyWith(
          homeSections: {
            ...defaults.homeSections,
            'listening_pulse': defaults.homeSections['listening_pulse']!
                .copyWith(visible: true),
          },
        );
      },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: SettingsView(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('On-Device AI & Transparency'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('On-Device AI & Transparency'), findsOneWidget);
    expect(find.text('tract-onnx'), findsOneWidget);
    expect(find.byKey(const Key('reset_ai_taste_button')), findsOneWidget);
  });
}
