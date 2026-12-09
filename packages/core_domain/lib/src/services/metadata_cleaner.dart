/// Strips website URLs, ripper/bitrate tags, brackets, file extensions,
/// and leading track numbers from messy audio metadata for clean display & lookup.
final class MetadataCleaner {
  const MetadataCleaner._();

  static final RegExp _extRegex = RegExp(
    r'\.(?:mp3|flac|wav|m4a|aac|ogg|opus|wma)$',
    caseSensitive: false,
  );
  static final RegExp _leadingTrackRegex = RegExp(r'^\d{1,3}[\s._-]+');
  static final RegExp _domainRegex = RegExp(
    r'(?:https?://)?(?:www\.)?[a-z0-9-]+(?:\.[a-z0-9-]+)*\.(?:com|net|org|in|co|io|info|se|pk|me|fm|club|cc|xyz)(?:/\S*)?',
    caseSensitive: false,
  );
  static final RegExp _parenRegex = RegExp(r'\([^)]*\)');
  static final RegExp _bracketRegex = RegExp(r'\[[^\]]*\]');
  static final RegExp _braceRegex = RegExp(r'\{[^}]*\}');
  static final RegExp _trailingDashRegex = RegExp(r'\s*-\s*[^-]*$');

  /// Returns a clean, human-readable title or artist string, falling back to
  /// the trimmed original if stripping leaves it empty.
  static String clean(String raw) {
    var v = raw.replaceAll('_', ' ').trim();
    if (v.isEmpty) return '';
    v = v.replaceAll(_extRegex, '');
    v = v.replaceFirst(_leadingTrackRegex, '');
    v = v.replaceAll(_domainRegex, '');
    v = v.replaceAll(_parenRegex, '');
    v = v.replaceAll(_bracketRegex, '');
    v = v.replaceAll(_braceRegex, '');
    v = v.replaceAll(_trailingDashRegex, '');
    v = v.replaceAll(RegExp(r'\s+'), ' ').trim();
    return v.isEmpty ? raw.trim() : v;
  }
}
