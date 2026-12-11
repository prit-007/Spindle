import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  group('PlaybackProgressInterpolator', () {
    test('projects at 1.0x between coarse engine ticks', () {
      final projected = PlaybackProgressInterpolator.project(
        anchorPosition: const Duration(seconds: 10),
        elapsedSinceAnchor: const Duration(milliseconds: 250),
        speed: 1.0,
        duration: const Duration(seconds: 30),
        isPlaying: true,
      );

      expect(projected, const Duration(milliseconds: 10250));
    });

    test('scales by playback speed at 1.5x', () {
      final projected = PlaybackProgressInterpolator.project(
        anchorPosition: const Duration(seconds: 10),
        elapsedSinceAnchor: const Duration(seconds: 1),
        speed: 1.5,
        duration: const Duration(seconds: 60),
        isPlaying: true,
      );

      expect(projected, const Duration(milliseconds: 11500));
    });

    test('clamps to track duration and never overshoots', () {
      final projected = PlaybackProgressInterpolator.project(
        anchorPosition: const Duration(milliseconds: 9900),
        elapsedSinceAnchor: const Duration(seconds: 1),
        speed: 1.0,
        duration: const Duration(seconds: 10),
        isPlaying: true,
      );

      expect(projected, const Duration(seconds: 10));
    });

    test('returns the anchor unchanged while paused', () {
      const anchor = Duration(seconds: 42);
      final projected = PlaybackProgressInterpolator.project(
        anchorPosition: anchor,
        elapsedSinceAnchor: const Duration(seconds: 5),
        speed: 1.0,
        duration: const Duration(minutes: 3),
        isPlaying: false,
      );

      expect(projected, anchor);
    });

    test('does not upper-clamp when duration is unknown', () {
      final projected = PlaybackProgressInterpolator.project(
        anchorPosition: const Duration(seconds: 10),
        elapsedSinceAnchor: const Duration(seconds: 20),
        speed: 1.0,
        duration: Duration.zero,
        isPlaying: true,
      );

      expect(projected, const Duration(seconds: 30));
    });

    test('treats negative elapsed and non-positive speed defensively', () {
      final projected = PlaybackProgressInterpolator.project(
        anchorPosition: const Duration(seconds: 5),
        elapsedSinceAnchor: const Duration(seconds: -3),
        speed: 0,
        duration: const Duration(minutes: 1),
        isPlaying: true,
      );

      expect(projected, const Duration(seconds: 5));
    });
  });
}
