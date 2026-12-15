/// A lyrics provider source with a priority for the fetch waterfall.
///
/// Providers are tried in priority order (lower = higher priority). The first
/// provider that returns non-null lyrics wins.
final class LyricsProvider {
  /// Creates a lyrics provider.
  const LyricsProvider({
    required this.name,
    required this.type,
    this.priority = 0,
    this.enabled = true,
  });

  /// Human-readable provider name (e.g. "LRCLIB", "Embedded Tags", "Sidecar").
  final String name;

  /// Provider category for grouping/display.
  final LyricsProviderType type;

  /// Priority order — lower values are tried first.
  final int priority;

  /// Whether this provider is enabled.
  final bool enabled;

  /// Creates a copy with the given fields replaced.
  LyricsProvider copyWith({
    String? name,
    LyricsProviderType? type,
    int? priority,
    bool? enabled,
  }) {
    return LyricsProvider(
      name: name ?? this.name,
      type: type ?? this.type,
      priority: priority ?? this.priority,
      enabled: enabled ?? this.enabled,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LyricsProvider &&
          other.name == name &&
          other.type == type &&
          other.priority == priority &&
          other.enabled == enabled;

  @override
  int get hashCode => Object.hash(name, type, priority, enabled);

  @override
  String toString() =>
      'LyricsProvider(name: $name, type: $type, priority: $priority, enabled: $enabled)';
}

/// Category of a lyrics provider.
enum LyricsProviderType {
  /// Embedded audio tags (USLT/LYRICS).
  embedded,

  /// Sidecar `.lrc`/`.elrc` files next to the audio file.
  sidecar,

  /// Online lyrics database (LRCLIB, etc.).
  online,

  /// Local cache (SQLite).
  cache,
}
