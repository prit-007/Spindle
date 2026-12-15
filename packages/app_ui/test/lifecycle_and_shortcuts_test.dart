import 'package:app_ui/src/app.dart';
import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/shell/adaptive_shell.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  testWidgets(
    'MusicPlayerApp does not call onDispose on inactive or paused, only on detached/dispose',
    (tester) async {
      var disposeCount = 0;
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MusicPlayerApp(
          controller: controller,
          onDispose: () async => disposeCount++,
        ),
      );
      await tester.pump();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(disposeCount, 0);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
      await tester.pump();
      expect(disposeCount, 1);
    },
  );

  testWidgets('resumed lifecycle defers non-urgent work past a quiet window', (
    tester,
  ) async {
    var resumedCalls = 0;
    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MusicPlayerApp(
        controller: controller,
        onResumed: () async => resumedCalls++,
      ),
    );
    await tester.pump();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(resumedCalls, 0);
    await tester.pump();
    expect(
      resumedCalls,
      0,
      reason: 'resume work must not run on the first frame',
    );

    await tester.pump(resumedWorkDelay - const Duration(milliseconds: 10));
    expect(resumedCalls, 0);

    await tester.pump(const Duration(milliseconds: 20));
    // Let the deferred callback's awaits finish.
    await tester.pump();
    expect(resumedCalls, 1);
  });

  testWidgets('AdaptiveShell handles Space play/pause and M mute shortcuts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: AdaptiveShell(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.isPlaying, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(controller.isPlaying, isTrue);

    expect(controller.isMuted, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pump();
    expect(controller.isMuted, isTrue);
  });

  testWidgets('AdaptiveShell pauses shell tickers while Now Playing is open', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: AdaptiveShell(controller: controller),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final shellTicker = find
        .ancestor(
          of: find.byKey(const ValueKey('shell_root'), skipOffstage: false),
          matching: find.byType(TickerMode, skipOffstage: false),
        )
        .first;
    expect(tester.widget<TickerMode>(shellTicker).enabled, isTrue);

    controller.playTrack(PlayerController.demoLibrary.first);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('mini_player_info')));
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.widget<TickerMode>(shellTicker).enabled, isFalse);
  });
}
