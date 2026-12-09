import 'track.dart';

/// A user-defined playlist of tracks.
final class Playlist {
  /// Creates a playlist.
  const Playlist({
    required this.id,
    required this.name,
    this.tracks = const [],
    this.createdAt,
    this.updatedAt,
  });

  /// Stable playlist id.
  final String id;

  /// Display name.
  final String name;

  /// Tracks in playlist order.
  final List<Track> tracks;

  /// Creation timestamp, when known.
  final DateTime? createdAt;

  /// Last modification timestamp, when known.
  final DateTime? updatedAt;

  /// Number of tracks.
  int get length => tracks.length;

  /// Whether the playlist has no tracks.
  bool get isEmpty => tracks.isEmpty;

  /// Creates a copy with the given fields replaced.
  Playlist copyWith({
    String? id,
    String? name,
    List<Track>? tracks,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      Playlist(
        id: id ?? this.id,
        name: name ?? this.name,
        tracks: tracks ?? this.tracks,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Playlist &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          _tracksEqual(tracks, other.tracks) &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        id,
        name,
        Object.hashAll(tracks),
        createdAt,
        updatedAt,
      );

  @override
  String toString() => 'Playlist($id, $name, ${tracks.length} tracks)';

  static bool _tracksEqual(List<Track> a, List<Track> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}
