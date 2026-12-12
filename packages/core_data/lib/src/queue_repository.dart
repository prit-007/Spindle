import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart';

import 'database.dart';
import 'mappers.dart';

final class DriftQueueRepository implements QueueRepository {
  DriftQueueRepository(this.db);

  final AppDatabase db;

  @override
  Future<PersistedQueue?> read() async {
    final session = await db.select(db.playbackSessions).getSingleOrNull();
    if (session == null) {
      return null;
    }

    final query = db.select(db.queueEntries).join([
      innerJoin(db.tracks, db.tracks.id.equalsExp(db.queueEntries.trackId)),
    ])..orderBy([OrderingTerm.asc(db.queueEntries.positionIndex)]);
    final rows = await query.get();
    final tracks = [
      for (final row in rows) row.readTable(db.tracks).toDomain(),
    ];
    if (tracks.isEmpty) {
      return null;
    }

    return PersistedQueue(
      tracks: tracks,
      activeIndex: session.activeIndex,
      position: Duration(milliseconds: session.positionMs),
      shuffleEnabled: session.shuffleEnabled,
      repeatMode: session.repeatMode,
    );
  }

  @override
  Future<void> write(PersistedQueue queue) async {
    if (queue.tracks.isEmpty) {
      await clear();
      return;
    }

    await db.transaction(() async {
      // Persist queue references only. Do NOT upsert full track metadata here:
      // queue writes happen on the hot playback path and full rows include large
      // waveform blobs; overwriting would also clobber indexer-healed fields.
      await db.batch((batch) {
        batch.insertAll(
          db.tracks,
          [
            for (final track in queue.tracks)
              TracksCompanion.insert(
                id: track.id,
                sourceId: Value(track.sourceId),
                uri: Value(track.uri?.toString()),
                title: track.title,
                artist: Value(track.artist),
                album: Value(track.album),
                durationMs: Value(track.duration.inMilliseconds),
              ),
          ],
          mode: InsertMode.insertOrIgnore,
        );
      });

      await db.delete(db.queueEntries).go();
      await db.batch((batch) {
        batch.insertAll(db.queueEntries, [
          for (final (index, track) in queue.tracks.indexed)
            QueueEntriesCompanion.insert(
              positionIndex: Value(index),
              trackId: track.id,
            ),
        ]);
      });

      await db
          .into(db.playbackSessions)
          .insertOnConflictUpdate(
            PlaybackSessionsCompanion.insert(
              singletonId: const Value(1),
              activeIndex: Value(queue.activeIndex),
              positionMs: Value(queue.position.inMilliseconds),
              shuffleEnabled: Value(queue.shuffleEnabled),
              repeatMode: queue.repeatMode,
              updatedAtMs: DateTime.now().millisecondsSinceEpoch,
            ),
          );
    });
  }

  @override
  Future<void> clear() async {
    await db.transaction(() async {
      await db.delete(db.queueEntries).go();
      await db.delete(db.playbackSessions).go();
    });
  }
}
