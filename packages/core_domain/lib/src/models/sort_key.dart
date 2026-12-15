/// Computes a normalized A–Z or `#` sort-group key for a track title/artist/album.
///
/// Supports Latin (including common accented characters), Devanagari, and
/// Gujarati via deterministic first-character transliteration, falling back
/// to `#` for digits, punctuation, or unknown scripts.
String computeTrackSortKey(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '#';

  for (final rune in trimmed.runes) {
    if ((rune >= 65 && rune <= 90) || (rune >= 97 && rune <= 122)) {
      return String.fromCharCode(rune).toUpperCase();
    }
    final foldedLatin = _latinFold[rune];
    if (foldedLatin != null) return foldedLatin;

    final devanagari = _devanagariGroup(rune);
    if (devanagari != null) return devanagari;

    final gujarati = _gujaratiGroup(rune);
    if (gujarati != null) return gujarati;

    // Skip leading punctuation/whitespace/quotes; digits map to '#'.
    if (rune >= 48 && rune <= 57) return '#';
    if (_isWordChar(rune)) return '#';
  }
  return '#';
}

bool _isWordChar(int rune) =>
    rune > 127 || (rune >= 48 && rune <= 57) || (rune >= 65 && rune <= 90) || (rune >= 97 && rune <= 122);

const Map<int, String> _latinFold = {
  0x00C0: 'A', 0x00C1: 'A', 0x00C2: 'A', 0x00C3: 'A', 0x00C4: 'A', 0x00C5: 'A',
  0x00E0: 'A', 0x00E1: 'A', 0x00E2: 'A', 0x00E3: 'A', 0x00E4: 'A', 0x00E5: 'A',
  0x00C7: 'C', 0x00E7: 'C',
  0x00C8: 'E', 0x00C9: 'E', 0x00CA: 'E', 0x00CB: 'E',
  0x00E8: 'E', 0x00E9: 'E', 0x00EA: 'E', 0x00EB: 'E',
  0x00CC: 'I', 0x00CD: 'I', 0x00CE: 'I', 0x00CF: 'I',
  0x00EC: 'I', 0x00ED: 'I', 0x00EE: 'I', 0x00EF: 'I',
  0x00D1: 'N', 0x00F1: 'N',
  0x00D2: 'O', 0x00D3: 'O', 0x00D4: 'O', 0x00D5: 'O', 0x00D6: 'O',
  0x00F2: 'O', 0x00F3: 'O', 0x00F4: 'O', 0x00F5: 'O', 0x00F6: 'O',
  0x00D9: 'U', 0x00DA: 'U', 0x00DB: 'U', 0x00DC: 'U',
  0x00F9: 'U', 0x00FA: 'U', 0x00FB: 'U', 0x00FC: 'U',
  0x00DD: 'Y', 0x00FD: 'Y', 0x00FF: 'Y',
};

String? _devanagariGroup(int r) {
  if (r < 0x0900 || r > 0x097F) return null;
  return _indicOffsetGroup(r - 0x0900);
}

String? _gujaratiGroup(int r) {
  if (r < 0x0A80 || r > 0x0AFF) return null;
  return _indicOffsetGroup(r - 0x0A80);
}

/// Shared Unicode block offset mapping for Devanagari (0x0900) & Gujarati (0x0A80).
String? _indicOffsetGroup(int offset) => switch (offset) {
  0x05 || 0x06 || 0x13 || 0x14 => 'A', // अ आ ओ औ
  0x07 || 0x08 => 'I',                 // इ ई
  0x09 || 0x0A => 'U',                 // उ ऊ
  0x0B => 'R',                         // ऋ
  0x0F || 0x10 => 'E',                 // ए ऐ
  0x15 || 0x16 || 0x58 || 0x59 => 'K', // क ख क़ ख़
  0x17 || 0x18 || 0x5A => 'G',         // ग घ ग़
  0x1A || 0x1B => 'C',                 // च छ
  0x1C || 0x1D || 0x5B => 'J',         // ज झ ज़
  0x1F || 0x20 || 0x24 || 0x25 => 'T', // ट ठ त थ
  0x21 || 0x22 || 0x26 || 0x27 => 'D', // ड ढ द ध
  0x23 || 0x28 => 'N',                 // ण न
  0x2A || 0x2B || 0x5E => 'P',         // प फ फ़
  0x2C || 0x2D => 'B',                 // ब भ
  0x2E => 'M',                         // म
  0x2F || 0x5F => 'Y',                 // य य़
  0x30 => 'R',                         // र
  0x32 || 0x33 => 'L',                 // ल ळ
  0x35 => 'V',                         // व
  0x36 || 0x37 || 0x38 => 'S',         // श ष स
  0x39 => 'H',                         // ह
  _ => '#',
};
