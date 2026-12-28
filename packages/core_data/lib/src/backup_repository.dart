import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core_domain/core_domain.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import 'database.dart';

/// Exports and imports the SQLite database (excluding re-fetchable caches) as
/// a gzipped JSON archive (`.mplaybackup`) with SHA-256 checksum verification
/// and a sibling `.m3u8` playlist fallback.
final class BackupRepository {
  BackupRepository(this._db);

  final AppDatabase _db;

  static const int formatVersion = 3;
  static const String extension = '.mplaybackup';
  static const String _magic = 'MORNYE_BACKUP_V1';

  /// Excludes re-fetchable caches (`lyrics_cache`).
  static const List<String> _allTables = [
    'tracks',
    'playlists',
    'queue_entries',
    'playback_session',
    'scrobble_outbox',
    'track_embeddings',
    'playlist_entries',
    'interaction_events',
    'ai_model_state',
    'device_dsp_profiles',
    'layout_configs',
    'installed_plugins',
    'plugin_repositories',
    'smart_playlists',
    'track_archive_meta',
  ];

  Future<BackupResult> exportToFile(
    String path, {
    Map<String, dynamic>? appSettings,
    Directory? pluginsRootDir,
  }) async {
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
      final installedPluginRows = (tables['installed_plugins'] as List)
          .cast<Map<String, dynamic>>();
      final pluginCount = installedPluginRows.length;

      final pluginBundles = await _packPluginBundles(
        installedPluginRows,
        pluginsRootDir: pluginsRootDir,
      );

      final tablesJson = jsonEncode(tables);
      final checksum = sha256.convert(utf8.encode(tablesJson)).toString();

      final metadata = BackupMetadata(
        version: formatVersion,
        createdAt: DateTime.now().toUtc(),
        schemaVersion: _db.schemaVersion,
        trackCount: trackCount,
        playlistCount: playlistCount,
        playCount: playCount,
        includesArtwork: false,
        includesLyrics: false,
        includesWaveforms: true,
        deviceCount: deviceCount,
        pluginCount: pluginCount,
        includesSettings: appSettings != null && appSettings.isNotEmpty,
        checksum: checksum,
      );

      final archive = <String, dynamic>{
        'magic': _magic,
        'metadata': metadata.toJson(),
        'tables': tables,
        if (appSettings != null && appSettings.isNotEmpty)
          'appSettings': appSettings,
        if (pluginBundles.isNotEmpty) 'pluginBundles': pluginBundles,
      };

      final json = jsonEncode(archive);
      final compressed = gzip.encode(utf8.encode(json));
      final file = File(path);
      await file.writeAsBytes(compressed, flush: true);

      // Write human-readable M3U8 playlist fallback alongside the backup.
      await _writeM3u8Fallback('$path.m3u8', tables);

      return BackupResult(success: true, metadata: metadata, filePath: path);
    } catch (e) {
      return BackupResult(success: false, error: e.toString());
    }
  }

  Future<void> _writeM3u8Fallback(
    String m3uPath,
    Map<String, dynamic> tables,
  ) async {
    final trackRows = (tables['tracks'] as List).cast<Map<String, dynamic>>();
    final trackById = <String, Map<String, dynamic>>{
      for (final row in trackRows)
        if (row['id'] is String) row['id'] as String: row,
    };
    final playlistRows = (tables['playlists'] as List)
        .cast<Map<String, dynamic>>();
    final entryRows = (tables['playlist_entries'] as List)
        .cast<Map<String, dynamic>>();

    final buf = StringBuffer()..writeln('#EXTM3U');
    for (final pl in playlistRows) {
      final pid = pl['id'];
      final name = pl['name'] ?? 'Playlist';
      buf.writeln('#PLAYLIST:$name');
      final entries = entryRows.where((e) => e['playlist_id'] == pid);
      for (final entry in entries) {
        final tr = trackById[entry['track_id']];
        if (tr == null) continue;
        final secs = ((tr['duration_ms'] as num?)?.toInt() ?? 0) ~/ 1000;
        final artist = tr['artist'] ?? '';
        final title = tr['title'] ?? '';
        final uri = tr['uri'] ?? '';
        buf.writeln('#EXTINF:$secs,$artist - $title');
        if (uri.toString().isNotEmpty) buf.writeln(uri);
      }
    }
    await File(m3uPath).writeAsString(buf.toString(), flush: true);
  }

  Future<RestoreResult> importFromFile(
    String path, {
    Directory? targetPluginsRootDir,
  }) async {
    try {
      final file = File(path);
      if (!await file.exists()) {
        return RestoreResult(success: false, error: 'File not found: $path');
      }

      final bytes = await file.readAsBytes();
      final String json;
      if (bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
        json = utf8.decode(gzip.decode(bytes));
      } else {
        json = utf8.decode(bytes);
      }

      final archive = jsonDecode(json) as Map<String, dynamic>;

      if (archive['magic'] != _magic) {
        return const RestoreResult(
          success: false,
          error: 'Invalid backup file: wrong magic header',
        );
      }

      final metadata = BackupMetadata.fromJson(
        (archive['metadata'] as Map).cast<String, dynamic>(),
      );
      final tables = (archive['tables'] as Map).cast<String, dynamic>();

      if (metadata.checksum != null) {
        final actualChecksum = sha256
            .convert(utf8.encode(jsonEncode(tables)))
            .toString();
        if (actualChecksum != metadata.checksum) {
          return const RestoreResult(
            success: false,
            error: 'Backup file checksum mismatch (file may be corrupted)',
          );
        }
      }

      final extractedPluginDirs = await _unpackPluginBundles(
        archive['pluginBundles'],
        targetPluginsRootDir: targetPluginsRootDir,
      );

      await _db.transaction(() async {
        for (final tableName in _allTables) {
          final rows = (tables[tableName] as List? ?? []);
          for (final row in rows) {
            final rowMap = Map<String, dynamic>.from(
              row as Map<String, dynamic>,
            );
            if (tableName == 'installed_plugins') {
              final pluginId = rowMap['plugin_id']?.toString();
              final newDir = pluginId != null
                  ? extractedPluginDirs[pluginId]
                  : null;
              if (newDir != null) {
                rowMap['install_dir_path'] = newDir;
              }
            }
            await _upsertRow(tableName, rowMap);
          }
        }
      });

      final rawSettings = archive['appSettings'];
      final appSettings = rawSettings is Map
          ? Map<String, dynamic>.from(rawSettings)
          : null;

      return RestoreResult(
        success: true,
        metadata: metadata,
        appSettings: appSettings,
      );
    } catch (e) {
      return RestoreResult(success: false, error: e.toString());
    }
  }

  Future<Map<String, Map<String, String>>> _packPluginBundles(
    List<Map<String, dynamic>> installedRows, {
    Directory? pluginsRootDir,
  }) async {
    final bundles = <String, Map<String, String>>{};
    for (final row in installedRows) {
      final pluginId = row['plugin_id']?.toString();
      if (pluginId == null || pluginId.isEmpty) continue;
      final recordedPath = row['install_dir_path']?.toString();
      Directory? dir;
      if (recordedPath != null &&
          recordedPath.isNotEmpty &&
          await Directory(recordedPath).exists()) {
        dir = Directory(recordedPath);
      } else if (pluginsRootDir != null) {
        final candidate = Directory(
          '${pluginsRootDir.path}${Platform.pathSeparator}$pluginId',
        );
        if (await candidate.exists()) {
          dir = candidate;
        }
      }
      if (dir == null) continue;
      final filesMap = <String, String>{};
      final basePath = dir.path;
      await for (final entity in dir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        final full = entity.path;
        if (!full.startsWith(basePath)) continue;
        var rel = full.substring(basePath.length);
        while (rel.startsWith('/') || rel.startsWith('\\')) {
          rel = rel.substring(1);
        }
        final normalizedRel = rel.replaceAll('\\', '/');
        if (normalizedRel.isEmpty || normalizedRel.contains('..')) continue;
        final content = await entity.readAsBytes();
        filesMap[normalizedRel] = base64Encode(content);
      }
      if (filesMap.isNotEmpty) {
        bundles[pluginId] = filesMap;
      }
    }
    return bundles;
  }

  Future<Map<String, String>> _unpackPluginBundles(
    Object? rawBundles, {
    Directory? targetPluginsRootDir,
  }) async {
    if (rawBundles is! Map || targetPluginsRootDir == null) {
      return const {};
    }
    if (!await targetPluginsRootDir.exists()) {
      await targetPluginsRootDir.create(recursive: true);
    }
    final restoredDirs = <String, String>{};
    for (final entry in rawBundles.entries) {
      final pluginId = entry.key.toString();
      if (pluginId.isEmpty ||
          pluginId.contains('..') ||
          pluginId.contains('/') ||
          pluginId.contains('\\')) {
        continue;
      }
      final files = entry.value;
      if (files is! Map) continue;
      final targetDir = Directory(
        '${targetPluginsRootDir.path}${Platform.pathSeparator}$pluginId',
      );
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }
      for (final fileEntry in files.entries) {
        final rel = fileEntry.key.toString().replaceAll('\\', '/');
        if (rel.isEmpty || rel.startsWith('/') || rel.contains('..')) continue;
        final encoded = fileEntry.value?.toString();
        if (encoded == null) continue;
        final outFile = File(
          '${targetDir.path}${Platform.pathSeparator}'
          '${rel.replaceAll('/', Platform.pathSeparator)}',
        );
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(base64Decode(encoded), flush: true);
      }
      restoredDirs[pluginId] = targetDir.path;
    }
    return restoredDirs;
  }

  Future<List<File>> listBackups(Directory directory) async {
    if (!await directory.exists()) return const [];
    return directory
        .listSync()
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
