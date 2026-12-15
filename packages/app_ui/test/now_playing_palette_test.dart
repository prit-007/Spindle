import 'package:app_ui/src/performance_monitor.dart';
import 'package:app_ui/src/theme/now_playing_palette.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'NowPlayingPalette clamps saturation and lightness for dark-safe tints',
    () {
      final neonYellow = const Color(0xFFFFFF00);
      final tint = NowPlayingPalette.resolveTint(neonYellow);
      final hsl = HSLColor.fromColor(tint);

      expect(hsl.saturation, inInclusiveRange(0.34, 0.86));
      expect(hsl.lightness, inInclusiveRange(0.24, 0.46));
    },
  );

  test(
    'NowPlayingPalette chooses WCAG-compliant black or white onAccentColor',
    () {
      final lightAccent = const Color(0xFFF59E0B);
      final darkAccent = const Color(0xFF1E1B4B);

      expect(
        NowPlayingPalette.onAccentColor(lightAccent),
        const Color(0xFF000000),
      );
      expect(
        NowPlayingPalette.onAccentColor(darkAccent),
        const Color(0xFFFFFFFF),
      );
    },
  );

  test('PerformanceMonitor exposes liteMode state and manual override', () {
    final monitor = PerformanceMonitor(attachToScheduler: false);
    addTearDown(monitor.dispose);

    expect(monitor.liteMode, isFalse);
    monitor.setLiteMode(true);
    expect(monitor.liteMode, isTrue);
  });
}
