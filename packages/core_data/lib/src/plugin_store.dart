import 'package:drift/drift.dart';

import 'database.dart';

/// A persisted installed source plugin.
final class InstalledPluginRecord {
  const InstalledPluginRecord({
    required this.pluginId,
    required this.manifestJson,
    required this.installDirPath,
    this.enabled = true,
    this.priorityOrder = 0,
    this.configJson = '{}',
    this.installedAtMs = 0,
  });

  final String pluginId;
  final String manifestJson;
  final String installDirPath;
  final bool enabled;
  final int priorityOrder;
  final String configJson;
  final int installedAtMs;
}

/// A persisted plugin repository subscription.
final class PluginRepositoryRecord {
  const PluginRepositoryRecord({
    required this.url,
    required this.name,
    this.lastSyncedAtMs,
  });

  final String url;
  final String name;
  final int? lastSyncedAtMs;
}

/// Drift-backed persistence for installed plugins and repository subscriptions.
///
/// Kept free of `plugin_host` so the data layer only deals in serialized
/// manifests. The composition root re-parses [InstalledPluginRecord.manifestJson]
/// during cold boot.
final class DriftPluginStore {
  DriftPluginStore(this.db);

  final AppDatabase db;

  Future<void> saveInstalled(InstalledPluginRecord record) async {
    await db
        .into(db.installedPlugins)
        .insertOnConflictUpdate(
          InstalledPluginsCompanion.insert(
            pluginId: record.pluginId,
            manifestJson: record.manifestJson,
            installDirPath: record.installDirPath,
            enabled: Value(record.enabled),
            priorityOrder: Value(record.priorityOrder),
            configJson: Value(record.configJson),
            installedAtMs: record.installedAtMs == 0
                ? DateTime.now().millisecondsSinceEpoch
                : record.installedAtMs,
          ),
        );
  }

  Future<List<InstalledPluginRecord>> allInstalled() async {
    final rows =
        await (db.select(db.installedPlugins)..orderBy([
              (t) => OrderingTerm.asc(t.priorityOrder),
              (t) => OrderingTerm.asc(t.pluginId),
            ]))
            .get();
    return [for (final row in rows) _toRecord(row)];
  }

  Future<InstalledPluginRecord?> installed(String pluginId) async {
    final row = await (db.select(
      db.installedPlugins,
    )..where((t) => t.pluginId.equals(pluginId))).getSingleOrNull();
    return row == null ? null : _toRecord(row);
  }

  Future<void> setEnabled(String pluginId, bool enabled) async {
    await (db.update(db.installedPlugins)
          ..where((t) => t.pluginId.equals(pluginId)))
        .write(InstalledPluginsCompanion(enabled: Value(enabled)));
  }

  Future<void> setPriorityOrder(List<String> pluginIds) async {
    await db.transaction(() async {
      for (final (index, pluginId) in pluginIds.indexed) {
        await (db.update(db.installedPlugins)
              ..where((t) => t.pluginId.equals(pluginId)))
            .write(InstalledPluginsCompanion(priorityOrder: Value(index)));
      }
    });
  }

  Future<void> saveConfig(String pluginId, String configJson) async {
    await (db.update(db.installedPlugins)
          ..where((t) => t.pluginId.equals(pluginId)))
        .write(InstalledPluginsCompanion(configJson: Value(configJson)));
  }

  Future<void> removeInstalled(String pluginId) async {
    await (db.delete(
      db.installedPlugins,
    )..where((t) => t.pluginId.equals(pluginId))).go();
  }

  Future<void> saveRepository(PluginRepositoryRecord record) async {
    await db
        .into(db.pluginRepositories)
        .insertOnConflictUpdate(
          PluginRepositoriesCompanion.insert(
            url: record.url,
            name: record.name,
            lastSyncedAtMs: Value(
              record.lastSyncedAtMs ?? DateTime.now().millisecondsSinceEpoch,
            ),
          ),
        );
  }

  Future<List<PluginRepositoryRecord>> allRepositories() async {
    final rows = await (db.select(
      db.pluginRepositories,
    )..orderBy([(t) => OrderingTerm.asc(t.name)])).get();
    return [
      for (final row in rows)
        PluginRepositoryRecord(
          url: row.url,
          name: row.name,
          lastSyncedAtMs: row.lastSyncedAtMs,
        ),
    ];
  }

  Future<void> removeRepository(String url) async {
    await (db.delete(
      db.pluginRepositories,
    )..where((t) => t.url.equals(url))).go();
  }

  InstalledPluginRecord _toRecord(InstalledPluginRow row) =>
      InstalledPluginRecord(
        pluginId: row.pluginId,
        manifestJson: row.manifestJson,
        installDirPath: row.installDirPath,
        enabled: row.enabled,
        priorityOrder: row.priorityOrder,
        configJson: row.configJson,
        installedAtMs: row.installedAtMs,
      );
}
