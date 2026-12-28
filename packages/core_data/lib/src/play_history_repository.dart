import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart';

import 'database.dart';

/// Drift-backed listening history & scrobble outbox repository.
final class DriftPlayHistoryRepository implements PlayHistoryRepository {
  DriftPlayHistoryRepository(this._db);

  final AppDatabase _db;

  @override
  Future<void> recordPlay(PlayHistoryEntry entry) async {
    await _db
        .into(_db.scrobbleOutbox)
        .insert(
          ScrobbleOutboxCompanion.insert(
            trackId: entry.trackId,
            sourceId: entry.sourceId,
            playedAtMs: entry.playedAt.toUtc().millisecondsSinceEpoch,
            durationMs: Value(entry.durationPlayed.inMilliseconds),
          ),
        );
  }

  @override
  Future<List<PlayHistoryEntry>> recentPlays({int limit = 100}) async {
    final rows =
        await (_db.select(_db.scrobbleOutbox)
              ..orderBy([(t) => OrderingTerm.desc(t.playedAtMs)])
              ..limit(limit))
            .get();
    return [
      for (final row in rows)
        PlayHistoryEntry(
          trackId: row.trackId,
          sourceId: row.sourceId,
          playedAt: DateTime.fromMillisecondsSinceEpoch(
            row.playedAtMs,
            isUtc: true,
          ),
          durationPlayed: Duration(milliseconds: row.durationMs),
        ),
    ];
  }

  @override
  Future<Map<String, int>> playCounts() async {
    final rows = await _db.select(_db.scrobbleOutbox).get();
    final counts = <String, int>{};
    for (final row in rows) {
      counts[row.trackId] = (counts[row.trackId] ?? 0) + 1;
    }
    return counts;
  }

  @override
  Future<Map<String, DateTime>> firstPlayedAt() async {
    final rows = await _db
        .customSelect(
          'SELECT track_id, MIN(played_at_ms) AS first_ms '
          'FROM scrobble_outbox GROUP BY track_id',
        )
        .get();
    final result = <String, DateTime>{};
    for (final row in rows) {
      final trackId = row.read<String>('track_id');
      final firstMs = row.readNullable<int>('first_ms');
      if (firstMs != null) {
        result[trackId] = DateTime.fromMillisecondsSinceEpoch(
          firstMs,
          isUtc: true,
        );
      }
    }
    return result;
  }
}
