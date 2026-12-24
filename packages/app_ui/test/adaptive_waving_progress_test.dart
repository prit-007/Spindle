import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/widgets/adaptive_waving_progress_bar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  testWidgets(
    'AdaptiveWavingProgressBar supports horizontal and vertical axes and tap-to-seek',
    (tester) async {
      double? sought;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: FTheme(
            data: buildStudioDarkTheme(touch: false),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 200,
                    height: 28,
                    child: AdaptiveWavingProgressBar(
                      key: const Key('h_wave'),
                      axis: Axis.horizontal,
                      progress: 0.4,
                      isPlaying: false,
                      accentColor: const Color(0xFF38BDF8),
                      onSeekFraction: (f) => sought = f,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: 28,
                    height: 160,
                    child: AdaptiveWavingProgressBar(
                      key: const Key('v_wave'),
                      axis: Axis.vertical,
                      progress: 0.6,
                      isPlaying: false,
                      accentColor: const Color(0xFFF59E0B),
                      onSeekFraction: (f) => sought = f,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('h_wave')));
      await tester.pump();
      expect(sought, isNotNull);
      expect(sought!, closeTo(0.5, 0.15));

      sought = null;
      await tester.tap(find.byKey(const Key('v_wave')));
      await tester.pump();
      expect(sought, isNotNull);
      expect(sought!, closeTo(0.5, 0.15));
    },
  );
}
