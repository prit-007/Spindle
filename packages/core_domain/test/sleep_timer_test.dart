import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  final start = DateTime.utc(2026, 1, 1, 22);

  group('SleepTimerPlan.timed', () {
    SleepTimerPlan plan() => SleepTimerPlan.timed(
      start,
      const Duration(seconds: 30),
      fadeWindow: const Duration(seconds: 15),
    );

    test('reports the full duration remaining at the start', () {
      expect(plan().remaining(start), const Duration(seconds: 30));
      expect(plan().isEndOfTrack, isFalse);
    });

    test('counts down and clamps to zero once elapsed', () {
      final p = plan();
      expect(
        p.remaining(start.add(const Duration(seconds: 20))),
        const Duration(seconds: 10),
      );
      expect(
        p.remaining(start.add(const Duration(seconds: 30))),
        Duration.zero,
      );
      expect(
        p.remaining(start.add(const Duration(seconds: 45))),
        Duration.zero,
      );
    });

    test('hasElapsed flips at the fire time', () {
      final p = plan();
      expect(p.hasElapsed(start.add(const Duration(seconds: 29))), isFalse);
      expect(p.hasElapsed(start.add(const Duration(seconds: 30))), isTrue);
    });

    test('does not attenuate before the fade window', () {
      expect(plan().volumeFactor(start), 1.0);
      expect(plan().volumeFactor(start.add(const Duration(seconds: 15))), 1.0);
    });

    test('attenuates logarithmically through the fade window', () {
      final factor = plan().volumeFactor(
        start.add(const Duration(seconds: 20)),
      );
      expect(factor, closeTo(0.1, 1e-6));
    });

    test('is silent at and after the fire time', () {
      final p = plan();
      expect(p.volumeFactor(start.add(const Duration(seconds: 30))), 0.0);
      expect(p.volumeFactor(start.add(const Duration(seconds: 40))), 0.0);
    });

    test('fade is monotonically non-increasing across the window', () {
      final p = plan();
      final samples = [
        for (var s = 15; s <= 30; s++)
          p.volumeFactor(start.add(Duration(seconds: s))),
      ];
      for (var i = 1; i < samples.length; i++) {
        expect(samples[i], lessThanOrEqualTo(samples[i - 1]));
      }
    });
  });

  group('SleepTimerPlan.endOfTrack', () {
    test('has no wall-clock countdown and never self-elapses', () {
      final p = SleepTimerPlan.endOfTrack();
      expect(p.isEndOfTrack, isTrue);
      expect(p.remaining(start), isNull);
      expect(p.hasElapsed(start.add(const Duration(hours: 5))), isFalse);
    });

    test('does not attenuate volume', () {
      final p = SleepTimerPlan.endOfTrack();
      expect(p.volumeFactor(start.add(const Duration(hours: 2))), 1.0);
    });
  });
}
