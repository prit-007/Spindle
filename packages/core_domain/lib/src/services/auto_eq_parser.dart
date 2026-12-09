import '../models/playback.dart';

/// Parsed parametric EQ profile from AutoEQ / Oratory1990 / Crinacle `.txt`.
final class AutoEqProfile {
  const AutoEqProfile({required this.preampDb, required this.bands});

  final double preampDb;
  final List<EqBand> bands;
}

/// Parses standard AutoEQ parametric `.txt` files into [EqBand]s.
final class AutoEqParser {
  const AutoEqParser._();

  static final RegExp _preampRe = RegExp(
    r'Preamp:\s*([-+]?\d+(?:\.\d+)?)\s*dB',
    caseSensitive: false,
  );
  static final RegExp _filterRe = RegExp(
    r'Filter\s+\d+:\s*ON\s+\w+\s+Fc\s+(\d+(?:\.\d+)?)\s*Hz\s+Gain\s+([-+]?\d+(?:\.\d+)?)\s*dB\s+Q\s+(\d+(?:\.\d+)?)',
    caseSensitive: false,
  );

  static AutoEqProfile parse(String text) {
    var preamp = 0.0;
    final bands = <EqBand>[];
    for (final raw in text.split(RegExp(r'\r?\n'))) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      final preampMatch = _preampRe.firstMatch(line);
      if (preampMatch != null) {
        preamp = double.tryParse(preampMatch.group(1)!) ?? 0.0;
        continue;
      }
      final filterMatch = _filterRe.firstMatch(line);
      if (filterMatch != null) {
        final fc = double.tryParse(filterMatch.group(1)!);
        final gain = double.tryParse(filterMatch.group(2)!);
        final q = double.tryParse(filterMatch.group(3)!);
        if (fc != null && gain != null && q != null && fc > 0 && q > 0) {
          bands.add(EqBand(frequencyHz: fc, gainDb: gain, q: q));
        }
      }
    }
    return AutoEqProfile(preampDb: preamp, bands: bands);
  }
}
