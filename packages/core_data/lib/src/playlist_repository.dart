import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart';

import 'database.dart';
import 'mappers.dart';

/// Drift-backed implementation of [PlaylistRepository].
final class DriftPlaylistRepository implements PlaylistRepository {
  DriftPlaylistRepository(this.db);

  final AppDatabase db;

  @override
  Future<List<Playlist>> allPlaylists() async {
    final rows = await db.select(db.playlists).get();
    final sorted = rows..sort(
      (a, b) {
        final aUpdated = a.updatedAtMs ?? a.createdAtMs ?? 0;
        final bUpdated = b.updatedAtMs ?? b.createdAtMs ?? 0;
        return bUpdated.compareTo(aUpdated);
      },
    );
    final result = <Playlist>[];
    for (final row in sorted) {
      result.add(await _playlistWithTracks(row));
    }
    return result;
  }

  @override
  Future<Playlist?> playlist(String id) async {
    final row = await (db.select(db.playlists)..where(
      (t) => t.id.equals(id),
    )).getSingleOrNull();
    if (row == null) {
      return null;
    }
    return _playlistWithTracks(row);
  }

  @override
  Future<Playlist> createPlaylist(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Playlist name must not be empty.');
    }
    final existing = await (db.select(db.playlists)..where(
      (t) => t.name.equals(trimmed),
    )).getSingleOrNull();
    if (existing != null) {
      throw ArgumentError('A playlist named "$trimmed" already exists.');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.into(db.playlists).insert(
      playlistCompanion(
        id: trimmed,
        name: trimmed,
        createdAt: DateTime.fromMillisecondsSinceEpoch(now),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(now),
      ),
    );
    return Playlist(
      id: trimmed,
      name: trimmed,
      createdAt: DateTime.fromMillisecondsSinceEpoch(now),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(now),
    );
  }

  @override
  Future<bool> renamePlaylist(String id, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    final row = await (db.select(db.playlists)..where(
      (t) => t.id.equals(id),
    )).getSingleOrNull();
    if (row == null) {
      return false;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    await (db.update(db.playlists)..where(
      (t) => t.id.equals(id),
    )).write(
      PlaylistsCompanion(
        name: Value(trimmed),
        updatedAtMs: Value(now),
      ),
    );
    return true;
  }

  @override
  Future<bool> deletePlaylist(String id) async {
    final result = await (db.delete(db.playlists)..where(
      (t) => t.id.equals(id),
    )).go();
    return result > 0;
  }

  @override
  Future<bool> setTracks(String playlistId, List<Track> tracks) async {
    final row = await (db.select(db.playlists)..where(
      (t) => t.id.equals(playlistId),
    )).getSingleOrNull();
    if (row == null) {
      return false;
    }

    await db.transaction(() async {
      await db.batch((batch) {
        batch.insertAllOnConflictUpdate(
          db.tracks,
          [for (final track in tracks) trackCompanion(track)],
        );
      });

      await db.customStatement(
        'DELETE FROM playlist_entries WHERE playlist_id = ?',
        [playlistId],
      );
      await db.batch((batch) {
        batch.insertAll(db.playlistEntries, [
          for (final (index, track) in tracks.indexed)
            playlistEntryCompanion(
              playlistId: playlistId,
              trackId: track.id,
              positionIndex: index,
            ),
        ]);
      });

      final now = DateTime.now().millisecondsSinceEpoch;
      await (db.update(db.playlists)..where(
        (t) => t.id.equals(playlistId),
      )).write(
        PlaylistsCompanion(updatedAtMs: Value(now)),
      );
    });
    return true;
  }

  @override
  Future<int> addTracks(String playlistId, List<Track> tracks) async {
    final row = await (db.select(db.playlists)..where(
      (t) => t.id.equals(playlistId),
    )).getSingleOrNull();
    if (row == null) {
      return 0;
    }

    final existing = await (db.select(db.playlistEntries)..where(
      (t) => t.playlistId.equals(playlistId),
    )).get();
    final existingIds = {for (final e in existing) e.trackId};

    final toAdd = <Track>[];
    for (final track in tracks) {
      if (!existingIds.contains(track.id)) {
        toAdd.add(track);
      }
    }

    if (toAdd.isEmpty) {
      return 0;
    }

    final maxPosition = existing.map((e) => e.positionIndex).reduce(
      (a, b) => a > b ? a : b,
    );

    await db.transaction(() async {
      await db.batch((batch) {
        batch.insertAllOnConflictUpdate(
          db.tracks,
          [for (final track in toAdd) trackCompanion(track)],
        );
      });

      await db.batch((batch) {
        batch.insertAll(db.playlistEntries, [
          for (final (index, track) in toAdd.indexed)
            playlistEntryCompanion(
              playlistId: playlistId,
              trackId: track.id,
              positionIndex: maxPosition + 1 + index,
            ),
        ]);
      });

      final now = DateTime.now().millisecondsSinceEpoch;
      await (db.update(db.playlists)..where(
        (t) => t.id.equals(playlistId),
      )).write(
        PlaylistsCompanion(updatedAtMs: Value(now)),
      );
    });
    return toAdd.length;
  }

  @override
  Future<bool> removeTrack(String playlistId, String trackId) async {
    final result = await (db.delete(db.playlistEntries)..where(
      (t) => t.playlistId.equals(playlistId) & t.trackId.equals(trackId),
    )).go();
    if (result > 0) {
      final now = DateTime.now().millisecondsSinceEpoch;
      await (db.update(db.playlists)..where(
        (t) => t.id.equals(playlistId),
      )).write(
        PlaylistsCompanion(updatedAtMs: Value(now)),
      );
    }
    return result > 0;
  }

  @override
  Future<bool> reorderTrack(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    final row = await (db.select(db.playlists)..where(
      (t) => t.id.equals(playlistId),
    )).getSingleOrNull();
    if (row == null) {
      return false;
    }

    final entries = await (db.select(db.playlistEntries)..where(
      (t) => t.playlistId.equals(playlistId),
    )).get();

    if (oldIndex < 0 ||
        oldIndex >= entries.length ||
        newIndex < 0 ||
        newIndex >= entries.length ||
        oldIndex == newIndex) {
      return false;
    }

    await db.transaction(() async {
      await db.customStatement(
        'DELETE FROM playlist_entries WHERE playlist_id = ?',
        [playlistId],
      );

      final ordered = <PlaylistEntryRow>[];
      for (var i = 0; i < entries.length; i++) {
        if (i != oldIndex) {
          ordered.add(entries[i]);
        }
      }
      ordered.insert(newIndex, entries[oldIndex]);

      await db.batch((batch) {
        batch.insertAll(db.playlistEntries, [
          for (final (index, entry) in ordered.indexed)
            PlaylistEntriesCompanion(
              playlistId: Value(playlistId),
              trackId: Value(entry.trackId),
              positionIndex: Value(index),
            ),
        ]);
      });

      final now = DateTime.now().millisecondsSinceEpoch;
      await (db.update(db.playlists)..where(
        (t) => t.id.equals(playlistId),
      )).write(
        PlaylistsCompanion(updatedAtMs: Value(now)),
      );
    });
    return true;
  }

  Future<Playlist> _playlistWithTracks(PlaylistRow row) async {
    final allEntries = await db.select(db.playlistEntries).get();
    final entries = allEntries
        .where((e) => e.playlistId == row.id)
        .toList()
      ..sort((a, b) => a.positionIndex.compareTo(b.positionIndex));
    final trackIds = entries.map((e) => e.trackId).toList();
    if (trackIds.isEmpty) {
      return row.toDomain();
    }
    final allTracks = await db.select(db.tracks).get();
    final tracksById = {for (final tr in allTracks) tr.id: tr.toDomain()};
    final tracks = <Track>[];
    for (final e in entries) {
      final track = tracksById[e.trackId];
      if (track != null) {
        tracks.add(track);
      }
    }
    return row.toDomain().copyWith(tracks: tracks);
  }
}
