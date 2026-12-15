import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  group('playbackCrossfadeGains', () {
    test(
      'returns equal-power cos/sin gains with constant energy at midpoint',
      () {
        final start = playbackCrossfadeGains(0.0);
        expect(start.outgoing, closeTo(1.0, 1e-6));
        expect(start.incoming, closeTo(0.0, 1e-6));

        final mid = playbackCrossfadeGains(0.5);
        expect(mid.outgoing, closeTo(math.sqrt1_2, 1e-6));
        expect(mid.incoming, closeTo(math.sqrt1_2, 1e-6));
        expect(
          mid.outgoing * mid.outgoing + mid.incoming * mid.incoming,
          closeTo(1.0, 1e-6),
        );

        final end = playbackCrossfadeGains(1.0);
        expect(end.outgoing, closeTo(0.0, 1e-6));
        expect(end.incoming, closeTo(1.0, 1e-6));
      },
    );
  });

  group('playbackNormalizationGain', () {
    test('converts dB or millibels to linear gain clamped safely', () {
      expect(playbackNormalizationGainDb(0.0), closeTo(1.0, 1e-6));
      expect(playbackNormalizationGainDb(-6.0), closeTo(0.501187, 1e-4));
      expect(playbackNormalizationGainMb(-600), closeTo(0.501187, 1e-4));
      expect(playbackNormalizationGainDb(20.0), 2.0);
    });
  });
}
