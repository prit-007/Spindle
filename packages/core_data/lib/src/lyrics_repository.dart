import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart';

import 'database.dart';
import 'lyrics_codec.dart';

final class DriftLyricsRepository implements LyricsRepository {
  DriftLyricsRepository(this.db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const negativeTtl = Duration(days: 7);

  final AppDatabase db;
  final DateTime Function() _now;

  @override
  Future<LyricsPayload?> read(Track track) async {
    final signature = lyricsSignature(track);
    final row = await (db.select(
      db.lyricsCache,
    )..where((c) => c.trackSignature.equals(signature))).getSingleOrNull();
    if (row == null) {
      return null;
    }

    final notFoundAt = row.notFoundAtMs;
    if (notFoundAt != null) {
      final age = _now().millisecondsSinceEpoch - notFoundAt;
      if (age < negativeTtl.inMilliseconds) {
        return null;
      }
      await (db.delete(
        db.lyricsCache,
      )..where((c) => c.trackSignature.equals(signature))).go();
      return null;
    }

    final payload = row.payloadJson;
    return payload == null ? null : decodeLyrics(payload);
  }

  @override
  Future<void> write(Track track, LyricsPayload lyrics) async {
    final now = _now().millisecondsSinceEpoch;
    await db
        .into(db.lyricsCache)
        .insertOnConflictUpdate(
          LyricsCacheCompanion.insert(
            trackSignature: lyricsSignature(track),
            trackId: track.id,
            sourceId: track.sourceId,
            payloadJson: Value(encodeLyrics(lyrics)),
            notFoundAtMs: const Value(null),
            updatedAtMs: now,
          ),
        );

    final text =
        lyrics.plainText ??
        lyrics.lines.map((line) => line.text).join('\n');
    if (text.isEmpty) {
      return;
    }
    await (db.update(db.tracks)..where(
          (t) => t.id.equals(track.id) & t.sourceId.equals(track.sourceId),
        ))
        .write(TracksCompanion(lyricsText: Value(text)));
  }

  @override
  Future<void> writeMiss(Track track, {required DateTime at}) async {
    await db
        .into(db.lyricsCache)
        .insertOnConflictUpdate(
          LyricsCacheCompanion.insert(
            trackSignature: lyricsSignature(track),
            trackId: track.id,
            sourceId: track.sourceId,
            payloadJson: const Value(null),
            notFoundAtMs: Value(at.millisecondsSinceEpoch),
            updatedAtMs: _now().millisecondsSinceEpoch,
          ),
        );
  }
}
