/// Splits collaborative artist credits while protecting canonical duos and bands.
final class MultiArtistParser {
  const MultiArtistParser._();

  static const Set<String> _protectedNames = {
    'simon & garfunkel',
    'ac/dc',
    'above & beyond',
    'hall & oates',
    'daryl hall & john oates',
    'earth, wind & fire',
    'florence + the machine',
    'tears for fears',
    'bell biv devoe',
    'brooks & dunn',
    'chase & status',
    'tiga & zyntherius',
    'angus & julia stone',
    'she & him',
    'iron & wine',
    'belle & sebastian',
    'mumford & sons',
    'tom petty & the heartbreakers',
    'nick cave & the bad seeds',
    'bob marley & the wailers',
    'the mamas & the papas',
  };

  static final RegExp _splitPattern = RegExp(
    r'\s*(?:,|;|\bfeaturing\b|\bfeat\.?(?!\w)|\bft\.?(?!\w)|\bwith\b|\bx\b|&|\+)\s*',
    caseSensitive: false,
  );

  static final RegExp _dotJoinPattern = RegExp(r'\.(?=[A-Za-z])');
  static final RegExp _multiSpacePattern = RegExp(r'\s+');
  static final RegExp _canonicalStripPattern = RegExp(r'[\s._\-]+');

  /// Normalizes spacing around initials/dots (e.g. `A.R.Rahman` -> `A.R. Rahman`).
  static String normalizeDisplay(String artist) {
    final trimmed = artist.trim();
    if (trimmed.isEmpty) return '';
    // Keep initials like "A.R." tight while separating the following word ("Rahman").
    final spaced = trimmed.replaceAllMapped(_dotJoinPattern, (m) {
      final idx = m.start;
      final rest = trimmed.substring(idx + 1);
      final nextDot = rest.indexOf('.');
      final hasWordAfter = rest.length > 1 && (nextDot == -1 || nextDot > 2);
      return hasWordAfter ? '. ' : '.';
    });
    return spaced.replaceAll(_multiSpacePattern, ' ').trim();
  }

  /// Canonical comparison key ignoring case, spaces, dots, and hyphens.
  static String canonicalKey(String artist) =>
      artist.toLowerCase().replaceAll(_canonicalStripPattern, '');

  /// Parses [rawArtist] into distinct normalized artist names.
  static List<String> parse(String rawArtist) {
    final clean = rawArtist.trim();
    if (clean.isEmpty) return const [];
    if (_protectedNames.contains(clean.toLowerCase())) {
      return [normalizeDisplay(clean)];
    }

    // Check if the string contains protected bands alongside featured guests.
    final parts = <String>[];
    final seenKeys = <String>{};
    var remaining = clean;
    for (final band in _protectedNames) {
      final idx = remaining.toLowerCase().indexOf(band);
      if (idx != -1) {
        final matched = normalizeDisplay(
          remaining.substring(idx, idx + band.length),
        );
        if (seenKeys.add(canonicalKey(matched))) {
          parts.add(matched);
        }
        remaining =
            '${remaining.substring(0, idx)} ${remaining.substring(idx + band.length)}'
                .trim();
      }
    }

    if (remaining.isNotEmpty) {
      for (final token in remaining.split(_splitPattern)) {
        final normalized = normalizeDisplay(token);
        if (normalized.isNotEmpty && seenKeys.add(canonicalKey(normalized))) {
          parts.add(normalized);
        }
      }
    }

    return List<String>.unmodifiable(parts);
  }
}
