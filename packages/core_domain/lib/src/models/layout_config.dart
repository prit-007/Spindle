/// Configuration for a single editable layout section.
final class LayoutSectionConfig {
  /// Creates a section config.
  const LayoutSectionConfig({
    required this.id,
    required this.label,
    this.visible = true,
    this.order = 0,
  });

  /// Stable section id (e.g. 'jump_back_in', 'quick_picks', 'recently_played').
  final String id;

  /// Human-readable label shown in the layout editor.
  final String label;

  /// Whether the section is visible on the screen.
  final bool visible;

  /// Display order (lower = shown first).
  final int order;

  /// Creates a copy with the given fields replaced.
  LayoutSectionConfig copyWith({
    String? id,
    String? label,
    bool? visible,
    int? order,
  }) =>
      LayoutSectionConfig(
        id: id ?? this.id,
        label: label ?? this.label,
        visible: visible ?? this.visible,
        order: order ?? this.order,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LayoutSectionConfig &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          label == other.label &&
          visible == other.visible &&
          order == other.order;

  @override
  int get hashCode => Object.hash(id, label, visible, order);

  @override
  String toString() =>
      'LayoutSectionConfig($id, visible=$visible, order=$order)';
}

/// User-configurable layout preferences for Home and Library screens.
///
/// Stored as JSON in Drift SQLite via [DriftLayoutRepository].
final class LayoutConfig {
  /// Creates a layout config.
  const LayoutConfig({
    required this.homeSections,
    required this.librarySections,
  });

  /// Home screen section configs, keyed by section id.
  final Map<String, LayoutSectionConfig> homeSections;

  /// Library screen section configs, keyed by section id.
  final Map<String, LayoutSectionConfig> librarySections;

  /// Creates a config with default section ordering and visibility.
  factory LayoutConfig.defaults() {
    final home = <String, LayoutSectionConfig>{
      'jump_back_in': const LayoutSectionConfig(
        id: 'jump_back_in',
        label: 'Jump Back In',
        visible: true,
        order: 0,
      ),
      'quick_picks': const LayoutSectionConfig(
        id: 'quick_picks',
        label: 'Quick Picks',
        visible: true,
        order: 1,
      ),
      'on_rotation': const LayoutSectionConfig(
        id: 'on_rotation',
        label: 'Your Albums',
        visible: true,
        order: 2,
      ),
      'sonic_mixes': const LayoutSectionConfig(
        id: 'sonic_mixes',
        label: 'Sonic Mixes',
        visible: true,
        order: 3,
      ),
      'pinned': const LayoutSectionConfig(
        id: 'pinned',
        label: 'Pinned',
        visible: false,
        order: 4,
      ),
      'listening_pulse': const LayoutSectionConfig(
        id: 'listening_pulse',
        label: 'Listening Pulse',
        visible: false,
        order: 5,
      ),
      'ai_picks': const LayoutSectionConfig(
        id: 'ai_picks',
        label: 'AI Picks for You',
        visible: false,
        order: 6,
      ),
      'auto_suggested_online': const LayoutSectionConfig(
        id: 'auto_suggested_online',
        label: 'Auto-Suggested Online',
        visible: false,
        order: 7,
      ),
    };
    final library = <String, LayoutSectionConfig>{
      'recently_played': const LayoutSectionConfig(
        id: 'recently_played',
        label: 'Recently Played',
        visible: true,
        order: 0,
      ),
      'most_played': const LayoutSectionConfig(
        id: 'most_played',
        label: 'Most Played',
        visible: true,
        order: 1,
      ),
      'tracks': const LayoutSectionConfig(
        id: 'tracks',
        label: 'Tracks',
        visible: true,
        order: 2,
      ),
      'albums': const LayoutSectionConfig(
        id: 'albums',
        label: 'Albums',
        visible: true,
        order: 3,
      ),
      'artists': const LayoutSectionConfig(
        id: 'artists',
        label: 'Artists',
        visible: true,
        order: 4,
      ),
      'playlists': const LayoutSectionConfig(
        id: 'playlists',
        label: 'Playlists',
        visible: true,
        order: 5,
      ),
      'folders': const LayoutSectionConfig(
        id: 'folders',
        label: 'Folders',
        visible: true,
        order: 6,
      ),
    };
    return LayoutConfig(homeSections: home, librarySections: library);
  }

  /// Serializes to JSON for Drift persistence.
  Map<String, dynamic> toJson() => {
        'homeSections': homeSections.map(
          (key, value) => MapEntry(key, <String, dynamic>{
            'id': value.id,
            'label': value.label,
            'visible': value.visible,
            'order': value.order,
          }),
        ),
        'librarySections': librarySections.map(
          (key, value) => MapEntry(key, <String, dynamic>{
            'id': value.id,
            'label': value.label,
            'visible': value.visible,
            'order': value.order,
          }),
        ),
      };

  /// Deserializes from JSON, merging with defaults for missing sections.
  factory LayoutConfig.fromJson(Map<String, dynamic> json) {
    final defaults = LayoutConfig.defaults();
    final homeMap = <String, LayoutSectionConfig>{};
    final homeJson = (json['homeSections'] as Map<String, dynamic>? ?? <String, dynamic>{});
    homeJson.forEach((key, value) {
      if (value is Map<String, dynamic>) {
        homeMap[key] = LayoutSectionConfig(
          id: (value['id'] as String?) ?? key,
          label: (value['label'] as String?) ?? key,
          visible: (value['visible'] as bool?) ?? true,
          order: ((value['order'] as num?)?.toInt()) ?? 0,
        );
      } else {
        homeMap[key] = defaults.homeSections[key]!;
      }
    });
    // Ensure all default sections exist
    for (final entry in defaults.homeSections.entries) {
      homeMap.putIfAbsent(entry.key, () => entry.value);
    }

    final libraryMap = <String, LayoutSectionConfig>{};
    final libraryJson = (json['librarySections'] as Map<String, dynamic>? ?? <String, dynamic>{});
    libraryJson.forEach((key, value) {
      if (value is Map<String, dynamic>) {
        libraryMap[key] = LayoutSectionConfig(
          id: (value['id'] as String?) ?? key,
          label: (value['label'] as String?) ?? key,
          visible: (value['visible'] as bool?) ?? true,
          order: ((value['order'] as num?)?.toInt()) ?? 0,
        );
      } else {
        libraryMap[key] = defaults.librarySections[key]!;
      }
    });
    for (final entry in defaults.librarySections.entries) {
      libraryMap.putIfAbsent(entry.key, () => entry.value);
    }

    return LayoutConfig(
      homeSections: homeMap,
      librarySections: libraryMap,
    );
  }

  /// Returns home sections sorted by order, filtered to visible only.
  List<LayoutSectionConfig> get visibleHomeSections {
    return homeSections.values
        .where((s) => s.visible)
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));
  }

  /// Returns library sections sorted by order, filtered to visible only.
  List<LayoutSectionConfig> get visibleLibrarySections {
    return librarySections.values
        .where((s) => s.visible)
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LayoutConfig &&
          runtimeType == other.runtimeType &&
          _mapsEqual(homeSections, other.homeSections) &&
          _mapsEqual(librarySections, other.librarySections);

  bool _mapsEqual<K, V>(Map<K, V> a, Map<K, V> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(homeSections, librarySections);

  @override
  String toString() =>
      'LayoutConfig(home=${homeSections.length}, library=${librarySections.length})';

  /// Creates a copy with the given fields replaced.
  LayoutConfig copyWith({
    Map<String, LayoutSectionConfig>? homeSections,
    Map<String, LayoutSectionConfig>? librarySections,
  }) =>
      LayoutConfig(
        homeSections: homeSections ?? this.homeSections,
        librarySections: librarySections ?? this.librarySections,
      );
}
