import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test('AutoEqParser parses Oratory1990 / Crinacle parametric text', () {
    const sample = '''
Preamp: -6.4 dB
Filter 1: ON LSC Fc 105 Hz Gain 5.5 dB Q 0.71
Filter 2: ON PK Fc 250 Hz Gain -2.1 dB Q 1.40
Filter 3: OFF PK Fc 1000 Hz Gain 3.0 dB Q 1.00
Filter 4: ON HSC Fc 8000 Hz Gain 2.4 dB Q 0.70
''';
    final parsed = AutoEqParser.parse(sample);
    expect(parsed.preampDb, closeTo(-6.4, 1e-6));
    expect(parsed.bands, hasLength(3));
    expect(parsed.bands[0].frequencyHz, 105);
    expect(parsed.bands[0].gainDb, 5.5);
    expect(parsed.bands[1].frequencyHz, 250);
    expect(parsed.bands[1].gainDb, -2.1);
    expect(parsed.bands[2].frequencyHz, 8000);
  });
}
