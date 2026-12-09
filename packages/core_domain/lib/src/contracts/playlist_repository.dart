import 'package:core_domain/core_domain.dart';

/// Persistence boundary for user-defined playlists.
abstract interface class PlaylistRepository {
  /// All playlists, sorted by most recently updated first.
  Future<List<Playlist>> allPlaylists();

  /// The playlist with [id], or null when none exists.
  Future<Playlist?> playlist(String id);

  /// Creates a new empty playlist with [name].
  ///
  /// Throws [ArgumentError] when [name] is empty or a playlist with the same
  /// name already exists.
  Future<Playlist> createPlaylist(String name);

  /// Renames the playlist with [id] to [newName].
  ///
  /// Returns false when no playlist with [id] exists.
  Future<bool> renamePlaylist(String id, String newName);

  /// Deletes the playlist with [id].
  ///
  /// Returns false when no playlist with [id] exists.
  Future<bool> deletePlaylist(String id);

  /// Replaces the tracks of [playlistId] with [tracks] in order.
  ///
  /// Returns false when no playlist with [playlistId] exists.
  Future<bool> setTracks(String playlistId, List<Track> tracks);

  /// Appends [tracks] to the end of [playlistId], skipping duplicates.
  ///
  /// Returns the number of tracks actually added.
  Future<int> addTracks(String playlistId, List<Track> tracks);

  /// Removes the track with [trackId] from [playlistId].
  ///
  /// Returns true when a track was removed.
  Future<bool> removeTrack(String playlistId, String trackId);

  /// Moves the track at [oldIndex] to [newIndex] within [playlistId].
  ///
  /// Returns false when either index is out of range.
  Future<bool> reorderTrack(String playlistId, int oldIndex, int newIndex);
}
