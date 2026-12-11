
/// Romanizes CJK text to romaji using a deterministic character map.
///
/// Currently supports Japanese hiragana and katakana. Other characters are
/// passed through unchanged. Runs in O(n) time.
String romanize(String text) {
  final buffer = StringBuffer();
  for (final ch in text.codeUnits) {
    final replacement = _kanaToRomaji[ch];
    if (replacement != null) {
      buffer.write(replacement);
    } else {
      buffer.writeCharCode(ch);
    }
  }
  return buffer.toString();
}

/// Maps common Japanese kana code points to romaji.
///
/// Only the most common kana are included; the full set can be expanded as
/// needed. This is intentionally deterministic and dependency-free.
final Map<int, String> _kanaToRomaji = {
  // Hiragana - vowels
  0x3042: 'a', 0x3044: 'i', 0x3046: 'u', 0x3048: 'e', 0x304a: 'o',
  // Hiragana - k
  0x304b: 'ka', 0x304d: 'ki', 0x304f: 'ku', 0x3051: 'ke', 0x3053: 'ko',
  // Hiragana - s
  0x3055: 'sa', 0x3057: 'shi', 0x3059: 'su', 0x305b: 'se', 0x305d: 'so',
  // Hiragana - t
  0x305f: 'ta', 0x3061: 'chi', 0x3063: 'tsu', 0x3065: 'te', 0x3067: 'to',
  // Hiragana - n
  0x3069: 'na', 0x306b: 'ni', 0x306d: 'nu', 0x306f: 'ne', 0x3071: 'no',
  // Hiragana - h
  0x3072: 'ha', 0x3075: 'hi', 0x3078: 'fu', 0x307b: 'he', 0x307d: 'ho',
  // Hiragana - m
  0x307f: 'ma', 0x3081: 'mi', 0x3083: 'mu', 0x3085: 'me', 0x3087: 'mo',
  // Hiragana - y
  0x3084: 'ya', 0x3086: 'yu', 0x3088: 'yo',
  // Hiragana - r
  0x3089: 'ra', 0x308b: 'ri', 0x308d: 'ru', 0x308f: 're', 0x3091: 'ro',
  // Hiragana - w
  0x3092: 'wa', 0x3093: 'n',
  // Katakana - vowels
  0x30a2: 'a', 0x30a4: 'i', 0x30a6: 'u', 0x30a8: 'e', 0x30aa: 'o',
  // Katakana - k
  0x30ab: 'ka', 0x30ad: 'ki', 0x30af: 'ku', 0x30b1: 'ke', 0x30b3: 'ko',
  // Katakana - s
  0x30b5: 'sa', 0x30b7: 'shi', 0x30b9: 'su', 0x30bb: 'se', 0x30bd: 'so',
  // Katakana - t
  0x30bf: 'ta', 0x30c1: 'chi', 0x30c3: 'tsu', 0x30c5: 'te', 0x30c7: 'to',
  // Katakana - n
  0x30c9: 'na', 0x30cb: 'ni', 0x30cd: 'nu', 0x30cf: 'ne', 0x30d1: 'no',
  // Katakana - h
  0x30d2: 'ha', 0x30d5: 'hi', 0x30d8: 'fu', 0x30db: 'he', 0x30dd: 'ho',
  // Katakana - m
  0x30de: 'ma', 0x30df: 'mi', 0x30e1: 'mu', 0x30e3: 'me', 0x30e5: 'mo',
  // Katakana - y
  0x30e4: 'ya', 0x30e6: 'yu', 0x30e8: 'yo',
  // Katakana - r
  0x30e9: 'ra', 0x30eb: 'ri', 0x30ed: 'ru', 0x30ef: 're', 0x30f1: 'ro',
  // Katakana - w
  0x30f2: 'wa', 0x30f3: 'n',
};

/// Translates text to [targetLanguage].
///
/// This is a placeholder that returns the input unchanged. Real translation
/// should be wired to provider plugins (e.g. LRCLIB translated lyrics, or a
/// local model via `local_ai`).
String translate(String text, {String targetLanguage = 'en'}) {
  return text;
}

/// Whether [text] contains CJK characters that could benefit from romanization.
bool hasCjk(String text) {
  for (final ch in text.codeUnits) {
    // CJK Unified Ideographs
    if (ch >= 0x4E00 && ch <= 0x9FFF) return true;
    // Hiragana
    if (ch >= 0x3040 && ch <= 0x309F) return true;
    // Katakana
    if (ch >= 0x30A0 && ch <= 0x30FF) return true;
    // Hangul
    if (ch >= 0xAC00 && ch <= 0xD7AF) return true;
  }
  return false;
}
