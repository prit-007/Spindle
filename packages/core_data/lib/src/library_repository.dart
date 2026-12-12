import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart';

import 'database.dart';
import 'mappers.dart';

final class DriftLibraryRepository implements LibraryRepository {
  DriftLibraryRepository(this.db);

  final AppDatabase db;

  @override
  Future<List<Track>> allTracks() async {
    final rows = await (db.select(db.tracks)..orderBy([
          (t) => OrderingTerm.asc(t.artist),
          (t) => OrderingTerm.asc(t.album),
          (t) => OrderingTerm.asc(t.title),
        ]))
        .get();
    return rows.map((row) => row.toDomain()).toList();
  }

  @override
  Future<List<Track>> search(String query, {int limit = 50}) async {
    final match = escapeFtsQuery(query);
    if (match.isEmpty || limit <= 0) {
      return const [];
    }

    final rows = await db
        .customSelect(
          'SELECT t.* FROM tracks t '
          'JOIN tracks_fts f ON f.rowid = t.rowid '
          'WHERE tracks_fts MATCH ? '
          'ORDER BY rank LIMIT ?',
          variables: [
            Variable.withString(match),
            Variable.withInt(limit),
          ],
          readsFrom: {db.tracks},
        )
        .get();

    return rows.map((row) => db.tracks.map(row.data).toDomain()).toList();
  }

  @override
  Future<void> upsertTracks(Iterable<Track> tracks) async {
    final companions = [for (final track in tracks) trackCompanion(track)];
    if (companions.isEmpty) {
      return;
    }
    await db.batch((batch) {
      batch.insertAllOnConflictUpdate(db.tracks, companions);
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
}

String escapeFtsQuery(String query) {
  final tokens = query
      .trim()
      .split(RegExp(r'\s+'))
      .where((token) => token.isNotEmpty);
  if (tokens.isEmpty) {
    return '';
  }
  return tokens
      .map((token) => '"${token.replaceAll('"', '""')}"*')
      .join(' ');
}
