import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart';

import 'database.dart';
import 'mappers.dart';

final class DriftLibraryRepository implements LibraryRepository {
  DriftLibraryRepository(this.db);

  final AppDatabase db;

  @override
  Future<List<Track>> allTracks() async {
    final rows =
        await (db.select(db.tracks)..orderBy([
              (t) => OrderingTerm.asc(t.artist),
              (t) => OrderingTerm.asc(t.album),
              (t) => OrderingTerm.asc(t.title),
            ]))
            .get();
    return rows.map((row) => row.toDomain()).toList();
  }

  @override
  Future<List<Track>> search(String query, {int limit = 50}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || limit <= 0) {
      return const [];
    }

    final seen = <String>{};
    final merged = <Track>[];

    final match = escapeFtsQuery(trimmed);
    if (match.isNotEmpty) {
      final rows = await db
          .customSelect(
            'SELECT t.* FROM tracks t '
            'JOIN tracks_fts f ON f.rowid = t.rowid '
            'WHERE tracks_fts MATCH ? '
            'ORDER BY rank LIMIT ?',
            variables: [Variable.withString(match), Variable.withInt(limit)],
            readsFrom: {db.tracks},
          )
          .get();
      for (final row in rows) {
        final track = db.tracks.map(row.data).toDomain();
        if (seen.add(track.id)) merged.add(track);
      }
    }

    if (merged.length < limit && trimmed.runes.any((r) => r > 127)) {
      final remaining = limit - merged.length;
      final pattern = '%$trimmed%';
      final likeRows = await db
          .customSelect(
            'SELECT * FROM tracks '
            'WHERE title LIKE ? OR artist LIKE ? OR coalesce(album, \'\') LIKE ? '
            'LIMIT ?',
            variables: [
              Variable.withString(pattern),
              Variable.withString(pattern),
              Variable.withString(pattern),
              Variable.withInt(remaining),
            ],
            readsFrom: {db.tracks},
          )
          .get();
      for (final row in likeRows) {
        final track = db.tracks.map(row.data).toDomain();
        if (seen.add(track.id)) merged.add(track);
      }
    }

    return merged;
  }

  @override
  Future<void> upsertTracks(Iterable<Track> tracks) async {
    final byId = <String, Track>{};
    final uriToId = <String, String>{};
    for (final track in tracks) {
      final uri = track.uri?.toString();
      if (uri != null && uri.isNotEmpty) {
        final prevId = uriToId[uri];
        if (prevId != null && prevId != track.id) {
          byId.remove(prevId);
        }
        uriToId[uri] = track.id;
      }
      byId[track.id] = track;
    }
    if (byId.isEmpty) {
      return;
    }

    final companions = [for (final track in byId.values) trackCompanion(track)];
    await db.transaction(() async {
      if (uriToId.isNotEmpty) {
        final uris = uriToId.keys.toList(growable: false);
        final staleIds = <String>[];
        for (var i = 0; i < uris.length; i += 500) {
          final chunk = uris.sublist(i, (i + 500).clamp(0, uris.length));
          final existing =
              await (db.selectOnly(db.tracks)
                    ..addColumns([db.tracks.id, db.tracks.uri])
                    ..where(db.tracks.uri.isIn(chunk)))
                  .get();
          for (final row in existing) {
            final existingId = row.read(db.tracks.id);
            final existingUri = row.read(db.tracks.uri);
            if (existingId != null &&
                existingUri != null &&
                uriToId[existingUri] != existingId) {
              staleIds.add(existingId);
            }
          }
        }
        for (var i = 0; i < staleIds.length; i += 500) {
          final chunk = staleIds.sublist(
            i,
            (i + 500).clamp(0, staleIds.length),
          );
          await (db.delete(db.tracks)..where((t) => t.id.isIn(chunk))).go();
        }
      }
      await db.batch((batch) {
        batch.insertAllOnConflictUpdate(db.tracks, companions);
      });
    });
  }

  @override
  Future<void> removeTrack(String trackId) async {
    await (db.delete(db.tracks)..where((t) => t.id.equals(trackId))).go();
  }

  @override
  Future<void> updateTrackDuration(String trackId, Duration duration) async {
    final ms = duration.inMilliseconds;
    if (ms <= 0) {
      return;
    }
    await (db.update(db.tracks)..where((t) => t.id.equals(trackId))).write(
      TracksCompanion(durationMs: Value(ms)),
    );
  }

  @override
  Future<void> updateTrackPalette(
    String trackId,
    int dominantColor, {
    int? secondaryColor,
  }) async {
    await (db.update(db.tracks)..where((t) => t.id.equals(trackId))).write(
      TracksCompanion(
        dominantColor: Value(dominantColor),
        secondaryColor: secondaryColor == null
            ? const Value.absent()
            : Value(secondaryColor),
      ),
    );
  }
}

String escapeFtsQuery(String query) {
  final tokens = query
      .trim()
      .split(RegExp(r'\s+'))
      .where((token) => token.isNotEmpty);
  if (tokens.isEmpty) {
    return '';
  }
  return tokens.map((token) => '"${token.replaceAll('"', '""')}"*').join(' ');
}
