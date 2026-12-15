import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test('DspProfile.standardFrequencies has 10 ISO bands', () {
    expect(DspProfile.standardFrequenciesHz, [
      31.25,
      62.5,
      125.0,
      250.0,
      500.0,
      1000.0,
      2000.0,
      4000.0,
      8000.0,
      16000.0,
    ]);
  });

  test('EqPreset.values produce 10-band profiles with expected names', () {
    for (final preset in EqPreset.values) {
      final profile = DspProfile.fromPreset(preset);
      expect(profile.eqBands, hasLength(10));
      for (var i = 0; i < 10; i++) {
        expect(
          profile.eqBands[i].frequencyHz,
          DspProfile.standardFrequenciesHz[i],
        );
      }
    }
    final flat = DspProfile.fromPreset(EqPreset.flat);
    expect(flat.eqBands.every((b) => b.gainDb == 0), isTrue);

    final bass = DspProfile.fromPreset(EqPreset.bassBoost);
    expect(bass.eqBands.first.gainDb, greaterThan(0));
  });

  test('DspProfile.copyWith updates selected fields only', () {
    const base = DspProfile(limiter: true, playbackSpeed: 1.0);
    final updated = base.copyWith(
      loudnessNormalization: true,
      playbackSpeed: 1.25,
    );
    expect(updated.loudnessNormalization, isTrue);
    expect(updated.playbackSpeed, 1.25);
    expect(updated.limiter, isTrue);
  });
}
