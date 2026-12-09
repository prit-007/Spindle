import 'package:audio_engine/src/engine/dsp_chain.dart';
import 'package:audio_engine/src/engine/mpv_player.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DspChain.fromProfile', () {
    test('a default profile keeps only the limiter at normal speed', () {
      final chain = DspChain.fromProfile(const DspProfile());

      expect(chain.effects, hasLength(1));
      expect(chain.effects.single, isA<MpvLimiterEffect>());
      expect(chain.playbackSpeed, 1);
    });

    test('maps every EQ band, loudness and limiter in signal-path order', () {
      final chain = DspChain.fromProfile(
        const DspProfile(
          eqBands: [
            EqBand(frequencyHz: 32, gainDb: 4, q: 0.7),
            EqBand(frequencyHz: 16000, gainDb: -3, q: 1.2),
          ],
          loudnessNormalization: true,
          limiter: true,
          playbackSpeed: 0.9,
        ),
      );

      expect(chain.playbackSpeed, 0.9);
      expect(chain.effects, hasLength(4));
      expect(chain.effects[0], isA<MpvEqEffect>());
      expect((chain.effects[0] as MpvEqEffect).frequencyHz, 32);
      expect((chain.effects[1] as MpvEqEffect).gainDb, -3);
      expect(chain.effects[2], isA<MpvLoudnormEffect>());
      expect(chain.effects[3], isA<MpvLimiterEffect>());
    });

    test('omits optional stages when disabled', () {
      final chain = DspChain.fromProfile(
        const DspProfile(limiter: false, loudnessNormalization: false),
      );

      expect(chain.effects, isEmpty);
    });
  });
}
