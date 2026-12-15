import 'package:app_ui/src/smoothed_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('starts idle at the given position', (tester) async {
    final progress = SmoothedProgress(vsync: const TestVSync(), widthPx: 1200);
    addTearDown(progress.dispose);

    expect(progress.value, Duration.zero);
    expect(progress.isAnimating, isFalse);
  });

  testWidgets('interpolates between ticks at 1.0x while playing', (
    tester,
  ) async {
    final progress = SmoothedProgress(vsync: const TestVSync(), widthPx: 1200);
    addTearDown(progress.dispose);

    progress.sync(
      position: const Duration(seconds: 10),
      duration: const Duration(minutes: 3),
      speed: 1.0,
      isPlaying: true,
    );
    expect(progress.isAnimating, isTrue);

    progress.projectElapsedForTest(const Duration(milliseconds: 250));

    expect(progress.value, const Duration(milliseconds: 10250));
  });

  testWidgets('scales interpolation by speed', (tester) async {
    final progress = SmoothedProgress(vsync: const TestVSync(), widthPx: 1200);
    addTearDown(progress.dispose);

    progress
      ..sync(
        position: const Duration(seconds: 10),
        duration: const Duration(minutes: 3),
        speed: 1.5,
        isPlaying: true,
      )
      ..projectElapsedForTest(const Duration(seconds: 1));

    expect(progress.value, const Duration(milliseconds: 11500));
  });

  testWidgets('clamps to the track duration', (tester) async {
    final progress = SmoothedProgress(vsync: const TestVSync(), widthPx: 1200);
    addTearDown(progress.dispose);

    progress
      ..sync(
        position: const Duration(milliseconds: 99500),
        duration: const Duration(seconds: 100),
        speed: 1.0,
        isPlaying: true,
      )
      ..projectElapsedForTest(const Duration(seconds: 2));

    expect(progress.value, const Duration(seconds: 100));
  });

  testWidgets('freezes at the anchor and stops the ticker while paused', (
    tester,
  ) async {
    final progress = SmoothedProgress(vsync: const TestVSync(), widthPx: 1200);
    addTearDown(progress.dispose);

    progress
      ..sync(
        position: const Duration(seconds: 10),
        duration: const Duration(minutes: 3),
        speed: 1.0,
        isPlaying: true,
      )
      ..sync(
        position: const Duration(seconds: 42),
        duration: const Duration(minutes: 3),
        speed: 1.0,
        isPlaying: false,
      )
      ..projectElapsedForTest(const Duration(seconds: 3));

    expect(progress.isAnimating, isFalse);
    expect(progress.value, const Duration(seconds: 42));
  });

  test('adaptiveClockIntervalMs scales with duration/width/speed and clamps 50..500', () {
    expect(
      SmoothedProgress.adaptiveClockIntervalMs(
        duration: const Duration(minutes: 3),
        widthPx: 1200,
        speed: 1.0,
      ),
      150,
    );
    expect(
      SmoothedProgress.adaptiveClockIntervalMs(
        duration: const Duration(seconds: 30),
        widthPx: 1200,
        speed: 1.0,
      ),
      50,
    );
    expect(
      SmoothedProgress.adaptiveClockIntervalMs(
        duration: const Duration(minutes: 30),
        widthPx: 1200,
        speed: 1.0,
      ),
      500,
    );
  });

  testWidgets(
    'clockListenable coalesces sub-interval ticks while fractionListenable updates',
    (tester) async {
      final progress = SmoothedProgress(
        vsync: const TestVSync(),
        widthPx: 1200,
      );
      addTearDown(progress.dispose);

      var clockNotifications = 0;
      progress.clockListenable.addListener(() => clockNotifications++);

      progress.sync(
        position: const Duration(seconds: 5),
        duration: const Duration(minutes: 3),
        speed: 1.0,
        isPlaying: true,
      );
      expect(clockNotifications, 1);

      // 16ms frame tick (< 150ms interval, same whole second) should NOT notify clockListenable
      progress.projectElapsedForTest(const Duration(milliseconds: 16));
      expect(progress.value, const Duration(seconds: 5, milliseconds: 16));
      expect(clockNotifications, 1);

      // Crossing the adaptive interval (160ms) notifies clockListenable
      progress.projectElapsedForTest(const Duration(milliseconds: 160));
      expect(clockNotifications, 2);
    },
  );
}
