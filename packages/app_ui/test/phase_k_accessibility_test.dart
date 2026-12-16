import 'dart:convert';
import 'dart:io';

import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/l10n/app_localizations.dart';
import 'package:app_ui/src/shell/adaptive_shell.dart';
import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/eq_panel.dart';
import 'package:app_ui/src/widgets/spectrum_analyzer.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

Widget _wrap(Widget child, {TextDirection direction = TextDirection.ltr}) {
  final theme = buildStudioDarkTheme(touch: true);
  return WidgetsApp(
    color: const Color(0xFF090A0D),
    builder: (context, _) => Directionality(
      textDirection: direction,
      child: FTheme(data: theme, child: child),
    ),
  );
}

void main() {
  testWidgets(
    'K1: WaveformSeekbar and EqPanel expose semantic labels/values/steps; decorative bars are excluded',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        double? soughtFraction;
        await tester.pumpWidget(
          _wrap(
            Center(
              child: SizedBox(
                width: 320,
                height: 60,
                child: WaveformSeekbar(
                  peaks: const [0.2, 0.5, 0.8],
                  color: const Color(0xFF444444),
                  playedColor: const Color(0xFFF59E0B),
                  progress: 0.25,
                  duration: const Duration(seconds: 100),
                  onSeek: (f) => soughtFraction = f,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final seekNode = tester.getSemantics(find.byType(WaveformSeekbar));
        expect(seekNode.label, 'Playback position');
        expect(seekNode.value, '00:25 of 01:40');
        final seekOwner = find
            .byType(WaveformSeekbar)
            .evaluate()
            .first
            .renderObject!
            .owner!
            .semanticsOwner!;
        seekOwner.performAction(seekNode.id, SemanticsAction.increase);
        expect(soughtFraction, closeTo(0.30, 0.001));

        // EqPanel band semantics (0.5 dB steps)
        var updatedGain = 0.0;
        await tester.pumpWidget(
          _wrap(
            SizedBox(
              width: 500,
              height: 360,
              child: EqPanel(
                profile: DspProfile.fromPreset(EqPreset.flat),
                selectedPreset: EqPreset.flat,
                onSelectPreset: (_) {},
                onBandChanged: (i, g) {
                  if (i == 0) updatedGain = g;
                },
                onReset: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final eqFinder = find
            .descendant(
              of: find.byType(EqPanel),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Semantics &&
                    (w.properties.label?.endsWith('Hz gain') ?? false),
              ),
            )
            .first;
        expect(eqFinder, findsOneWidget);
        final eqNode = tester.getSemantics(eqFinder);
        expect(eqNode.label, endsWith('Hz gain'));
        expect(eqNode.value, '0.0 dB');
        final eqOwner = eqFinder
            .evaluate()
            .first
            .renderObject!
            .owner!
            .semanticsOwner!;
        eqOwner.performAction(eqNode.id, SemanticsAction.increase);
        expect(updatedGain, closeTo(0.5, 0.001));

        // Decorative bars & spectrum excluded from semantics
        await tester.pumpWidget(
          _wrap(
            const Column(
              children: [
                AudioEqualizerBars(isPlaying: false, color: Color(0xFFF59E0B)),
                SizedBox(
                  width: 120,
                  height: 60,
                  child: SpectrumVisualizer(
                    color: Color(0xFFF59E0B),
                    seed: 1,
                    isPlaying: false,
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(AudioEqualizerBars),
            matching: find.byType(ExcludeSemantics),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(SpectrumVisualizer),
            matching: find.byType(ExcludeSemantics),
          ),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'K2: primary Now Playing play/pause touch target is at least 48x48dp',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pumpAndSettle();

      final playSize = tester.getSize(
        find.byKey(const Key('play_pause_morph_container')),
      );
      expect(playSize.width, greaterThanOrEqualTo(48));
      expect(playSize.height, greaterThanOrEqualTo(48));
    },
  );

  testWidgets(
    'K4: Reduce motion switch disables animated visuals and sets MediaQuery.disableAnimations',
    (tester) async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      controller.setReduceMotion(true);
      await tester.pumpAndSettle();

      expect(controller.animatedBackgroundEnabled, isFalse);
      expect(controller.spectrumEnabled, isFalse);
      expect(controller.breathingArtworkEnabled, isFalse);
      final ctx = tester.element(find.byType(AdaptiveShell));
      expect(MediaQuery.disableAnimationsOf(ctx), isTrue);
    },
  );

  testWidgets(
    'K5: RTL layout renders LibraryView without overflow and ARB files match keys',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          LibraryView(controller: controller),
          direction: TextDirection.rtl,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LibraryView), findsOneWidget);

      final en = jsonDecode(
        File('lib/l10n/app_en.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      final hi = jsonDecode(
        File('lib/l10n/app_hi.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      final gu = jsonDecode(
        File('lib/l10n/app_gu.arb').readAsStringSync(),
      ) as Map<String, dynamic>;

      final enKeys = en.keys.where((k) => !k.startsWith('@')).toSet();
      expect(hi.keys.where((k) => !k.startsWith('@')).toSet(), enKeys);
      expect(gu.keys.where((k) => !k.startsWith('@')).toSet(), enKeys);
      expect(hi['@@x-review-status'], contains('TODO(review)'));
      expect(gu['@@x-review-status'], contains('TODO(review)'));
      expect(
        AppLocalizations.delegate.isSupported(const Locale('en', 'IN')),
        isTrue,
      );
    },
  );
}
