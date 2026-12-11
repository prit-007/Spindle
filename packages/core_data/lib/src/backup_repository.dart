import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart';

import 'database.dart';

/// Exports and imports the entire SQLite database plus settings as a portable
/// JSON archive (`.mplaybackup`).
final class BackupRepository {
  BackupRepository(this._db);

  final AppDatabase _db;

  static const int formatVersion = 1;
  static const String extension = '.mplaybackup';
  static const String _magic = 'MORNYE_BACKUP_V1';

  static const List<String> _allTables = [
    'tracks',
    'playlists',
    'queue_entries',
    'playback_session',
    'lyrics_cache',
    'scrobble_outbox',
    'track_embeddings',
    'playlist_entries',
    'interaction_events',
    'ai_model_state',
    'device_dsp_profiles',
    'layout_configs',
    'installed_plugins',
    'plugin_repositories',
  ];

  Future<BackupResult> exportToFile(String path) async {
    try {
      final tables = <String, dynamic>{};

      for (final tableName in _allTables) {
        final selectable = _db.customSelect('SELECT * FROM $tableName');
        final rows = await selectable.get();
        tables[tableName] = rows
            .map((r) => Map<String, dynamic>.from(r.data))
            .toList();
      }

      final trackCount = (tables['tracks'] as List).length;
      final playlistCount = (tables['playlists'] as List).length;
      final playCount = (tables['scrobble_outbox'] as List).length;
      final deviceCount = (tables['device_dsp_profiles'] as List).length;

      final metadata = BackupMetadata(
        version: formatVersion,
        createdAt: DateTime.now().toUtc(),
        schemaVersion: _db.schemaVersion,
        trackCount: trackCount,
        playlistCount: playlistCount,
        playCount: playCount,
        includesArtwork: true,
        includesLyrics: true,
        includesWaveforms: true,
        deviceCount: deviceCount,
      );

      final archive = <String, dynamic>{
        'magic': _magic,
        'metadata': metadata.toJson(),
        'tables': tables,
      };

      final json = jsonEncode(archive);
      final file = File(path);
      await file.writeAsString(json, flush: true);

      return BackupResult(success: true, metadata: metadata);
    } catch (e) {
      return BackupResult(success: false, error: e.toString());
    }
  }

  Future<RestoreResult> importFromFile(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) {
        return RestoreResult(success: false, error: 'File not found: $path');
      }

      final json = await file.readAsString();
      final archive = jsonDecode(json) as Map<String, dynamic>;

      if (archive['magic'] != _magic) {
        return RestoreResult(
          success: false,
          error: 'Invalid backup file: wrong magic header',
        );
      }

      final metadata = BackupMetadata.fromJson(
        (archive['metadata'] as Map).cast<String, dynamic>(),
      );
      final tables = archive['tables'] as Map<String, dynamic>;

      for (final tableName in _allTables) {
        final rows = (tables[tableName] as List? ?? []);
        for (final row in rows) {
          await _upsertRow(
            tableName,
            Map<String, dynamic>.from(row as Map<String, dynamic>),
          );
        }
      }

      return RestoreResult(success: true, metadata: metadata);
    } catch (e) {
      return RestoreResult(success: false, error: e.toString());
    }
  }

  Future<List<File>> listBackups(Directory directory) async {
    if (!await directory.exists()) return const [];
    return directory.listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith(extension))
        .toList()
      ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
  }

  Future<void> _upsertRow(String tableName, Map<String, dynamic> row) async {
    if (row.isEmpty) return;
    final columns = row.keys.join(', ');
    final placeholders = row.keys.map((_) => '?').join(', ');
    final values = row.values.toList();
    await _db.customInsert(
      'INSERT OR REPLACE INTO $tableName ($columns) VALUES ($placeholders)',
      variables: values.map((v) => Variable(v)).toList(),
    );
  }
}
