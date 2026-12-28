import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart';

import 'database.dart';

/// Drift-backed persistence for per-track personal archive metadata.
final class DriftTrackArchiveRepository implements TrackArchiveRepository {
  DriftTrackArchiveRepository(this._db);

  final AppDatabase _db;

  static TrackArchiveMeta _fromRow(TrackArchiveMetaRow row) {
    LyricVideoMood? mood;
    final rawMood = row.lyricVideoMoodOverride;
    if (rawMood != null && rawMood.isNotEmpty) {
      for (final value in LyricVideoMood.values) {
        if (value.name == rawMood) {
          mood = value;
          break;
        }
      }
    }
    return TrackArchiveMeta(
      trackId: row.trackId,
      personalNote: row.personalNote,
      goldenLineIndex: row.goldenLineIndex,
      lyricVideoMoodOverride: mood,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        row.updatedAtMs,
        isUtc: true,
      ),
    );
  }

  @override
  Future<Map<String, TrackArchiveMeta>> loadAll() async {
    final rows = await _db.select(_db.trackArchiveMetaTable).get();
    return {for (final row in rows) row.trackId: _fromRow(row)};
  }

  @override
  Future<TrackArchiveMeta?> getForTrack(String trackId) async {
    final row = await (_db.select(
      _db.trackArchiveMetaTable,
    )..where((t) => t.trackId.equals(trackId))).getSingleOrNull();
    return row == null ? null : _fromRow(row);
  }

  @override
  Future<void> upsert(TrackArchiveMeta meta) async {
    await _db
        .into(_db.trackArchiveMetaTable)
        .insertOnConflictUpdate(
          TrackArchiveMetaTableCompanion.insert(
            trackId: meta.trackId,
            personalNote: Value(meta.personalNote),
            goldenLineIndex: Value(meta.goldenLineIndex),
            lyricVideoMoodOverride: Value(meta.lyricVideoMoodOverride?.name),
            updatedAtMs: meta.updatedAt.toUtc().millisecondsSinceEpoch,
          ),
        );
  }

  @override
  Future<void> deleteForTrack(String trackId) async {
    await (_db.delete(
      _db.trackArchiveMetaTable,
    )..where((t) => t.trackId.equals(trackId))).go();
  }
}
