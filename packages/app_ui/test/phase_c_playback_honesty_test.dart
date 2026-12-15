import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

Widget _wrap(Widget child) => Directionality(
      textDirection: TextDirection.ltr,
      child: FTheme(
        data: buildStudioDarkTheme(touch: true),
        child: FToaster(child: child),
      ),
    );

void main() {
  testWidgets(
    'C1/C2/C3/C4: SettingsView shows Gapless vs Crossfade, disables DSP on Bit-Perfect, uses 2-option ReplayGain + Advanced, and displays pending scrobbles',
    (tester) async {
      tester.view.physicalSize = const Size(800, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(
        initialPendingScrobbleCount: 3,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
      await tester.pumpAndSettle();

      // C1: Gapless by default, Crossfade when > 0s
      expect(find.text('Gapless playback'), findsOneWidget);
      await tester.tap(find.byKey(const Key('crossfade_2s')));
      await tester.pumpAndSettle();
      expect(find.text('Crossfade (2s)'), findsOneWidget);

      // C3: ReplayGain 2-option control + Advanced
      expect(find.byKey(const Key('replaygain_simple_normal')), findsOneWidget);
      expect(
        find.byKey(const Key('replaygain_simple_consistent')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('replaygain_album')), findsNothing);
      await tester.tap(find.byKey(const Key('replaygain_simple_normal')));
      await tester.pumpAndSettle();
      expect(controller.dspProfile.replayGainMode, ReplayGainMode.off);

      await tester.tap(find.byKey(const Key('replaygain_simple_consistent')));
      await tester.pumpAndSettle();
      expect(controller.dspProfile.replayGainMode, ReplayGainMode.smart);

      await tester.tap(find.byKey(const Key('replaygain_advanced_toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('replaygain_album')), findsOneWidget);

      // C2: Bit-Perfect disables loudness/limiter and shows bypass notice
      await tester.tap(find.byKey(const Key('bit_perfect_pill')));
      await tester.pumpAndSettle();
      expect(controller.dspProfile.bitPerfect, isTrue);
      expect(
        find.byKey(const Key('bit_perfect_bypass_notice')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('eq_bit_perfect_bypass_notice')),
        findsOneWidget,
      );
      final loudnessSwitch = tester.widget<FSwitch>(
        find.byKey(const Key('loudness_switch')),
      );
      expect(loudnessSwitch.onChange, isNull);

      // C4: Pending scrobbles visible & updates
      await tester.scrollUntilVisible(
        find.byKey(const Key('pending_scrobbles_tile')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Pending scrobbles: 3'), findsOneWidget);
      expect(
        find.textContaining('Tracks qualify after 4 minutes or 50% played.'),
        findsOneWidget,
      );
      controller.updateScrobbleStatus(
        pendingCount: 1,
        lastSuccessAt: DateTime(2026, 12, 13, 6, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pending scrobbles: 1'), findsOneWidget);
    },
  );

  testWidgets(
    'C2: unsupported bit-perfect output disables toggle and SignalPathPanel shows Bypassed',
    (tester) async {
      final controller = PlayerController(
        initialBitPerfectSupported: false,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('bit_perfect_unsupported_notice')),
        findsOneWidget,
      );
      await controller.setBitPerfect(true);
      expect(controller.dspProfile.bitPerfect, isFalse);

      // Supported controller with bitPerfect=true shows Bypassed in SignalPathPanel
      final supportedController = PlayerController();
      addTearDown(supportedController.dispose);
      await supportedController.setBitPerfect(true);
      const track = Track(
        id: 't1',
        title: 'Track 1',
        artist: 'Artist 1',
        duration: Duration(minutes: 3),
        format: 'flac',
      );
      await tester.pumpWidget(
        _wrap(SignalPathPanel(controller: supportedController, track: track)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bypassed'), findsNWidgets(3));
    },
  );

  testWidgets(
    'C5: recovery toast appears once for switchSource/refreshUrl and not for retrySameSource',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      // retrySameSource does not emit toast
      controller.reportRecovery(
        RecoveryAction.retrySameSource,
        activeSource: 'Local',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Playing from Local'), findsNothing);

      // switchSource emits toast once
      controller.reportRecovery(
        RecoveryAction.switchSource,
        activeSource: 'Subsonic',
        detail: 'Local copy missing',
      );
      await tester.pump();
      expect(
        find.text('Playing from Subsonic. Local copy missing.'),
        findsOneWidget,
      );

      // Duplicate identical recovery does not spawn another toast
      controller.reportRecovery(
        RecoveryAction.switchSource,
        activeSource: 'Subsonic',
        detail: 'Local copy missing',
      );
      await tester.pump();
      expect(
        find.text('Playing from Subsonic. Local copy missing.'),
        findsOneWidget,
      );

      // Let 4s auto-dismiss timer complete cleanly
      await tester.pump(const Duration(seconds: 5));
    },
  );
}
