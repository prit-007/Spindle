import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart';

import 'database.dart' hide SmartPlaylist;

/// Persists [SmartPlaylist] rule definitions in Drift SQLite.
final class DriftSmartPlaylistRepository {
  DriftSmartPlaylistRepository(this._db);

  final AppDatabase _db;

  Future<List<SmartPlaylist>> all() async {
    final rows = await (_db.select(
      _db.smartPlaylists,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAtMs)])).get();
    return [
      for (final row in rows)
        SmartPlaylist(
          id: row.id,
          name: row.name,
          rules: (jsonDecode(row.rulesJson) as List)
              .map(
                (r) => SmartPlaylistRule.fromJson(
                  (r as Map).cast<String, dynamic>(),
                ),
              )
              .toList(),
        ),
    ];
  }

  Future<void> save(SmartPlaylist playlist) async {
    await _db
        .into(_db.smartPlaylists)
        .insertOnConflictUpdate(
          SmartPlaylistsCompanion.insert(
            id: playlist.id,
            name: playlist.name,
            rulesJson: jsonEncode([for (final r in playlist.rules) r.toJson()]),
            updatedAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
  }

  Future<void> delete(String id) async {
    await (_db.delete(_db.smartPlaylists)..where((t) => t.id.equals(id))).go();
  }
}
