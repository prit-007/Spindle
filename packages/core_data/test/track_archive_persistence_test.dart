import 'dart:convert';
import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('v14 -> v15 migration preserves existing tracks and creates track_archive_meta', () async {
    // Ensure sqlite3 Linux override is initialized via openMemoryDb().
    final warmup = openMemoryDb();
    await warmup.close();

    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute('''
              CREATE TABLE tracks (
                id TEXT NOT NULL PRIMARY KEY,
                source_id TEXT NOT NULL DEFAULT 'local',
                title TEXT NOT NULL,
                artist TEXT NOT NULL DEFAULT 'Unknown Artist',
                album TEXT,
                composer TEXT,
                genre TEXT,
                year INTEGER,
                track_number INTEGER,
                disc_number INTEGER,
                bitrate INTEGER,
                sample_rate INTEGER,
                format TEXT,
                duration_ms INTEGER NOT NULL DEFAULT 0,
                uri TEXT,
                artwork_uri TEXT,
                thumbnail_uri TEXT,
                dominant_color INTEGER,
                secondary_color INTEGER,
                sort_key TEXT NOT NULL DEFAULT '#',
                is_live INTEGER NOT NULL DEFAULT 0,
                waveform_peaks BLOB,
                dedup_hash TEXT,
                mtime_ms INTEGER NOT NULL DEFAULT 0,
                byte_size INTEGER NOT NULL DEFAULT 0,
                updated_at_ms INTEGER NOT NULL DEFAULT 0
              );
            ''');
          raw.execute('''
              INSERT INTO tracks (id, title, artist) VALUES ('t_v14', 'Old Song', 'Artist');
            ''');
          raw.execute('PRAGMA user_version = 14;');
        },
      ),
    );
    addTearDown(db.close);

    expect(db.schemaVersion, 15);
    final tracks = await db.customSelect('SELECT id, title FROM tracks').get();
    expect(tracks.map((e) => e.read<String>('id')), contains('t_v14'));

    final repo = DriftTrackArchiveRepository(db);
    await repo.upsert(
      TrackArchiveMeta(
        trackId: 't_v14',
        personalNote: 'Survived v14 upgrade',
        goldenLineIndex: 2,
        lyricVideoMoodOverride: LyricVideoMood.monsoonBallad,
        updatedAt: DateTime.utc(2026, 12, 28),
      ),
    );
    final loaded = await repo.getForTrack('t_v14');
    expect(loaded, isNotNull);
    expect(loaded!.personalNote, 'Survived v14 upgrade');
    expect(loaded.goldenLineIndex, 2);
    expect(loaded.lyricVideoMoodOverride, LyricVideoMood.monsoonBallad);
  });

  test('DriftTrackArchiveRepository and DriftPlayHistoryRepository round-trip archive state', () async {
    final db = openMemoryDb();
    addTearDown(db.close);

    final archiveRepo = DriftTrackArchiveRepository(db);
    final historyRepo = DriftPlayHistoryRepository(db);

    final t1 = DateTime.utc(2026, 10, 12, 22, 15);
    final t2 = DateTime.utc(2026, 11, 2, 18, 00);
    await historyRepo.recordPlay(PlayHistoryEntry(trackId: 't1', playedAt: t2));
    await historyRepo.recordPlay(PlayHistoryEntry(trackId: 't1', playedAt: t1));

    final counts = await historyRepo.playCounts();
    final firstHeard = await historyRepo.firstPlayedAt();
    expect(counts['t1'], 2);
    expect(firstHeard['t1'], t1);

    await archiveRepo.upsert(
      TrackArchiveMeta(
        trackId: 't1',
        personalNote: 'Rainy drive home',
        goldenLineIndex: 1,
        lyricVideoMoodOverride: LyricVideoMood.midnightArchive,
        updatedAt: DateTime.utc(2026, 12, 28),
      ),
    );

    final freshRepo = DriftTrackArchiveRepository(db);
    final all = await freshRepo.loadAll();
    expect(all['t1']?.personalNote, 'Rainy drive home');
    expect(all['t1']?.goldenLineIndex, 1);
    expect(all['t1']?.lyricVideoMoodOverride, LyricVideoMood.midnightArchive);

    await freshRepo.deleteForTrack('t1');
    expect(await freshRepo.getForTrack('t1'), isNull);
  });

  test('BackupRepository exports and restores track_archive_meta and handles legacy backups', () async {
    final tmpDir = await Directory.systemTemp.createTemp('archive_backup_');
    addTearDown(() => tmpDir.delete(recursive: true));

    final db1 = openMemoryDb();
    addTearDown(db1.close);
    final repo1 = DriftTrackArchiveRepository(db1);
    await repo1.upsert(
      TrackArchiveMeta(
        trackId: 't_bk',
        personalNote: 'Late-night loop',
        goldenLineIndex: 4,
        lyricVideoMoodOverride: LyricVideoMood.kineticCut,
        updatedAt: DateTime.utc(2026, 12, 28),
      ),
    );

    final backupPath = '${tmpDir.path}/test${BackupRepository.extension}';
    final exportRes = await BackupRepository(db1).exportToFile(backupPath);
    expect(exportRes.success, isTrue);

    final db2 = openMemoryDb();
    addTearDown(db2.close);
    final importRes = await BackupRepository(db2).importFromFile(backupPath);
    expect(importRes.success, isTrue);

    final restored = await DriftTrackArchiveRepository(db2).getForTrack('t_bk');
    expect(restored?.personalNote, 'Late-night loop');
    expect(restored?.goldenLineIndex, 4);
    expect(restored?.lyricVideoMoodOverride, LyricVideoMood.kineticCut);

    // Legacy backup missing track_archive_meta table key imports cleanly.
    final legacyTables = <String, dynamic>{
      'tracks': <dynamic>[],
      'playlists': <dynamic>[],
      'queue_entries': <dynamic>[],
      'playback_session': <dynamic>[],
      'scrobble_outbox': <dynamic>[],
      'track_embeddings': <dynamic>[],
      'playlist_entries': <dynamic>[],
      'interaction_events': <dynamic>[],
      'ai_model_state': <dynamic>[],
      'device_dsp_profiles': <dynamic>[],
      'layout_configs': <dynamic>[],
      'installed_plugins': <dynamic>[],
      'plugin_repositories': <dynamic>[],
    };
    final checksum = sha256
        .convert(utf8.encode(jsonEncode(legacyTables)))
        .toString();
    final legacyArchive = <String, dynamic>{
      'magic': 'MORNYE_BACKUP_V1',
      'metadata': BackupMetadata(
        version: 2,
        createdAt: DateTime.utc(2026, 12, 1),
        schemaVersion: 14,
        trackCount: 0,
        playlistCount: 0,
        playCount: 0,
        includesArtwork: false,
        includesLyrics: false,
        includesWaveforms: true,
        deviceCount: 0,
        checksum: checksum,
      ).toJson(),
      'tables': legacyTables,
    };
    final legacyPath = '${tmpDir.path}/legacy${BackupRepository.extension}';
    await File(legacyPath)
        .writeAsBytes(gzip.encode(utf8.encode(jsonEncode(legacyArchive))));

    final db3 = openMemoryDb();
    addTearDown(db3.close);
    final legacyRes = await BackupRepository(db3).importFromFile(legacyPath);
    expect(legacyRes.success, isTrue);
  });
}
