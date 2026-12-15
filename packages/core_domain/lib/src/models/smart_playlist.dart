import 'package:core_domain/src/models/track.dart';

/// Supported rule types for [SmartPlaylist].
enum SmartPlaylistRuleType {
  addedWithinDays,
  formatEquals,
  losslessOnly,
  notPlayedWithinDays,
  mostSkipped,
  genreEquals,
  artistEquals,
}

/// A single filter rule inside a [SmartPlaylist].
final class SmartPlaylistRule {
  const SmartPlaylistRule({
    required this.type,
    this.stringValue,
    this.intValue,
  });

  factory SmartPlaylistRule.fromJson(Map<String, dynamic> json) =>
      SmartPlaylistRule(
        type: SmartPlaylistRuleType.values.firstWhere(
          (t) => t.name == json['type'],
          orElse: () => SmartPlaylistRuleType.losslessOnly,
        ),
        stringValue: json['stringValue'] as String?,
        intValue: (json['intValue'] as num?)?.toInt(),
      );

  final SmartPlaylistRuleType type;
  final String? stringValue;
  final int? intValue;

  Map<String, dynamic> toJson() => {
        'type': type.name,
        if (stringValue != null) 'stringValue': stringValue,
        if (intValue != null) 'intValue': intValue,
      };
}

/// Rule-based playlist evaluated dynamically against the library.
final class SmartPlaylist {
  const SmartPlaylist({
    required this.id,
    required this.name,
    required this.rules,
  });

  factory SmartPlaylist.fromJson(Map<String, dynamic> json) => SmartPlaylist(
        id: json['id'] as String,
        name: json['name'] as String,
        rules: (json['rules'] as List? ?? const [])
            .map((r) => SmartPlaylistRule.fromJson((r as Map).cast<String, dynamic>()))
            .toList(),
      );

  final String id;
  final String name;
  final List<SmartPlaylistRule> rules;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'rules': [for (final r in rules) r.toJson()],
      };
}

/// Evaluates [SmartPlaylist] rules (combined with logical AND).
final class SmartPlaylistEvaluator {
  static List<Track> evaluate(
    SmartPlaylist playlist,
    List<Track> library, {
    Map<String, DateTime> addedAt = const {},
    Map<String, DateTime> lastPlayedAt = const {},
    Map<String, int> skipCounts = const {},
    DateTime? now,
  }) {
    if (playlist.rules.isEmpty) return const [];
    final clock = now ?? DateTime.now();
    return library
        .where(
          (track) => playlist.rules.every(
            (rule) => _matches(
              track,
              rule,
              addedAt: addedAt,
              lastPlayedAt: lastPlayedAt,
              skipCounts: skipCounts,
              now: clock,
            ),
          ),
        )
        .toList();
  }

  static bool _matches(
    Track track,
    SmartPlaylistRule rule, {
    required Map<String, DateTime> addedAt,
    required Map<String, DateTime> lastPlayedAt,
    required Map<String, int> skipCounts,
    required DateTime now,
  }) {
    switch (rule.type) {
      case SmartPlaylistRuleType.addedWithinDays:
        final days = rule.intValue ?? 30;
        final added = addedAt[track.id];
        if (added == null) return false;
        return now.difference(added).inDays <= days;
      case SmartPlaylistRuleType.formatEquals:
        final target = (rule.stringValue ?? '').trim().toLowerCase();
        return target.isNotEmpty &&
            (track.format ?? '').trim().toLowerCase() == target;
      case SmartPlaylistRuleType.losslessOnly:
        final fmt = (track.format ?? '').trim().toUpperCase();
        return fmt == 'FLAC' ||
            fmt == 'ALAC' ||
            fmt == 'WAV' ||
            fmt == 'AIFF' ||
            (track.sampleRate ?? 0) > 44100;
      case SmartPlaylistRuleType.notPlayedWithinDays:
        final days = rule.intValue ?? 30;
        final last = lastPlayedAt[track.id];
        if (last == null) return true;
        return now.difference(last).inDays >= days;
      case SmartPlaylistRuleType.mostSkipped:
        final minSkips = rule.intValue ?? 2;
        return (skipCounts[track.id] ?? 0) >= minSkips;
      case SmartPlaylistRuleType.genreEquals:
        final target = (rule.stringValue ?? '').trim().toLowerCase();
        return target.isNotEmpty &&
            (track.genre ?? '').trim().toLowerCase() == target;
      case SmartPlaylistRuleType.artistEquals:
        final target = (rule.stringValue ?? '').trim().toLowerCase();
        return target.isNotEmpty &&
            track.artist.trim().toLowerCase().contains(target);
    }
  }
}
