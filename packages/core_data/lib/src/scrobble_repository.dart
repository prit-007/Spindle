import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart';

import 'database.dart';

/// Offline-first queue for ListenBrainz / Last.fm scrobbles.
final class DriftScrobbleRepository {
  DriftScrobbleRepository(this._db);

  final AppDatabase _db;

  /// Enqueues a qualified play (`>= 50%` or `>= 4 min`) into `scrobble_outbox`.
  Future<void> enqueuePlay(
    Track track, {
    required Duration playedDuration,
    DateTime? at,
  }) async {
    final totalMs = track.duration.inMilliseconds;
    final playedMs = playedDuration.inMilliseconds;
    final qualified =
        playedMs >= 240000 || (totalMs > 0 && playedMs >= totalMs * 0.5);
    if (!qualified) return;

    final payload = jsonEncode({
      'listened_at':
          ((at ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000),
      'track_metadata': {
        'artist_name': track.artist,
        'track_name': track.title,
        if (track.album != null) 'release_name': track.album,
      },
    });

    await _db
        .into(_db.scrobbleOutbox)
        .insert(
          ScrobbleOutboxCompanion.insert(
            trackId: track.id,
            sourceId: track.sourceId,
            playedAtMs: (at ?? DateTime.now().toUtc()).millisecondsSinceEpoch,
            durationMs: Value(playedMs),
            payloadJson: Value(payload),
          ),
        );
  }

  Future<List<ScrobbleRow>> pendingBatch({int limit = 25}) {
    return (_db.select(_db.scrobbleOutbox)
          ..orderBy([(r) => OrderingTerm.asc(r.playedAtMs)])
          ..limit(limit))
        .get();
  }

  Future<int> pendingCount() async {
    final rows = await _db.select(_db.scrobbleOutbox).get();
    return rows.length;
  }

  Future<void> markSubmitted(List<int> ids) async {
    if (ids.isEmpty) return;
    await (_db.delete(_db.scrobbleOutbox)..where((r) => r.id.isIn(ids))).go();
  }
}
