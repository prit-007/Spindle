import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_ui/src/widgets/waveform_seekbar.dart';

void main() {
  testWidgets('renders a waveform and reports seek fractions', (tester) async {
    double? seek;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 200,
            child: WaveformSeekbar(
              peaks: const [0.2, 0.5, 1, 0.4, 0.8],
              color: const Color(0xFF222222),
              playedColor: const Color(0xFF4488FF),
              progress: 0.4,
              onSeek: (value) => seek = value,
            ),
          ),
        ),
      ),
    );

    expect(find.byType(CustomPaint), findsWidgets);

    final topLeft = tester.getTopLeft(find.byType(WaveformSeekbar));
    await tester.tapAt(topLeft + const Offset(150, 28));

    expect(seek, isNotNull);
    expect(seek, closeTo(0.75, 0.01));
  });

  testWidgets('does not report seeks when disabled', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 200,
            child: WaveformSeekbar(
              peaks: [0.5],
              color: Color(0xFF222222),
              playedColor: Color(0xFF4488FF),
            ),
          ),
        ),
      ),
    );

    final topLeft = tester.getTopLeft(find.byType(WaveformSeekbar));
    await tester.tapAt(topLeft + const Offset(100, 28));
  });

  testWidgets('supports drag scrubbing preview and active playing pulse', (
    tester,
  ) async {
    double? seek;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 200,
            child: WaveformSeekbar(
              peaks: const [0.3, 0.7, 0.5, 0.9, 0.4, 0.6],
              color: const Color(0xFF222222),
              playedColor: const Color(0xFFF59E0B),
              progress: 0.25,
              duration: const Duration(minutes: 4),
              isPlaying: true,
              onSeek: (value) => seek = value,
            ),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 120));
    final topLeft = tester.getTopLeft(find.byType(WaveformSeekbar));
    final gesture = await tester.startGesture(topLeft + const Offset(40, 28));
    await gesture.moveTo(topLeft + const Offset(120, 28));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('waveform_scrub_pill')), findsOneWidget);

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(seek, isNotNull);
    expect(seek!, closeTo(0.6, 0.05));
  });

  testWidgets('emits scrub start/update/end as track-relative durations', (
    tester,
  ) async {
    final starts = <Duration>[];
    final updates = <Duration>[];
    final ends = <Duration>[];

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 200,
            child: WaveformSeekbar(
              peaks: const [0.3, 0.7, 0.5, 0.9, 0.4, 0.6],
              color: const Color(0xFF222222),
              playedColor: const Color(0xFFF59E0B),
              progress: 0.25,
              duration: const Duration(minutes: 4),
              onScrubStart: starts.add,
              onScrubUpdate: updates.add,
              onScrubEnd: ends.add,
              onScrubCancel: (_) {},
              onSeek: (_) {},
            ),
          ),
        ),
      ),
    );

    final topLeft = tester.getTopLeft(find.byType(WaveformSeekbar));
    final gesture = await tester.startGesture(topLeft + const Offset(40, 28));
    await gesture.moveTo(topLeft + const Offset(80, 28));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveTo(topLeft + const Offset(120, 28));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 50));

    expect(starts, hasLength(1));
    expect(updates, isNotEmpty);
    expect(ends, hasLength(1));
    // 4 min * 0.6 = 144 s at the release point.
    expect(ends.single.inSeconds, closeTo(144, 4));
  });
}
