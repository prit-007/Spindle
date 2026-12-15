import 'dart:convert';

import 'package:core_domain/core_domain.dart';

import 'database.dart';

/// Persists [LayoutConfig] in Drift SQLite.
final class DriftLayoutRepository {
  DriftLayoutRepository(this._db);

  final AppDatabase _db;

  /// Saves the layout config for a screen ('home' or 'library').
  Future<void> save(String screenId, LayoutConfig config) async {
    final encoded = jsonEncode(config.toJson());
    await _db
        .into(_db.layoutConfigs)
        .insertOnConflictUpdate(
          LayoutConfigsCompanion.insert(
            screenId: screenId,
            configJson: encoded,
            updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
  }

  /// Loads the layout config for a screen, returning defaults if none saved.
  Future<LayoutConfig> load(String screenId) async {
    final row = await (_db.select(
      _db.layoutConfigs,
    )..where((t) => t.screenId.equals(screenId))).getSingleOrNull();
    if (row == null) return LayoutConfig.defaults();
    final map = jsonDecode(row.configJson) as Map<String, dynamic>;
    return LayoutConfig.fromJson(map);
  }
}
