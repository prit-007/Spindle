import 'dart:convert';
import 'dart:io';

import 'package:core_data/core_data.dart' hide SmartPlaylist;
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('BackupRepository exports & restores smart_playlists, appSettings, and portable plugin bundles', () async {
    final tmpDir = await Directory.systemTemp.createTemp('all_in_one_backup_');
    addTearDown(() => tmpDir.delete(recursive: true));

    final sourcePluginsDir = Directory('${tmpDir.path}/device_a/plugins')
      ..createSync(recursive: true);
    final pluginADir = Directory('${sourcePluginsDir.path}/com.example.radio')
      ..createSync(recursive: true);
    await File('${pluginADir.path}/manifest.json').writeAsString(
      jsonEncode({'id': 'com.example.radio', 'version': '1.0.0'}),
    );
    await File('${pluginADir.path}/index.js')
        .writeAsString('export function search() { return []; }');

    final db1 = openMemoryDb();
    addTearDown(db1.close);

    // Seed smart playlist
    final smartRepo1 = DriftSmartPlaylistRepository(db1);
    await smartRepo1.save(
      SmartPlaylist(
        id: 'sp_late',
        name: 'Late Night FLAC',
        rules: const [
          SmartPlaylistRule(
            type: SmartPlaylistRuleType.formatEquals,
            stringValue: 'FLAC',
          ),
        ],
      ),
    );

    // Seed installed plugin pointing to Device A path
    final pluginStore1 = DriftPluginStore(db1);
    await pluginStore1.saveInstalled(
      InstalledPluginRecord(
        pluginId: 'com.example.radio',
        manifestJson: jsonEncode({
          'id': 'com.example.radio',
          'name': 'Example Radio',
          'version': '1.0.0',
          'entrypoint': 'index.js',
        }),
        installDirPath: pluginADir.path,
        enabled: true,
        priorityOrder: 0,
        configJson: jsonEncode({'region': 'global'}),
      ),
    );

    final exportedSettings = <String, dynamic>{
      'themePreset': 'metrolist',
      'blurBackdrop': false,
      'lyricFontSize': 24.0,
      'autoQueueEnabled': false,
      'smartReplaceEnabled': true,
      'selectedPreset': 'bassBoost',
      'customRadioScanUrls': ['https://radio.example.com/stations.m3u'],
      'pluginStates': {
        'audius': {'enabled': true},
      },
    };

    final backupPath = '${tmpDir.path}/transfer${BackupRepository.extension}';
    final exportRes = await BackupRepository(db1).exportToFile(
      backupPath,
      appSettings: exportedSettings,
      pluginsRootDir: sourcePluginsDir,
    );
    expect(exportRes.success, isTrue);
    expect(exportRes.metadata?.includesSettings, isTrue);
    expect(exportRes.metadata?.pluginCount, 1);

    // Import on Device B with a completely different plugins root directory
    final targetPluginsDir = Directory('${tmpDir.path}/device_b/plugins')
      ..createSync(recursive: true);
    final db2 = openMemoryDb();
    addTearDown(db2.close);

    final importRes = await BackupRepository(db2)
        .importFromFile(backupPath, targetPluginsRootDir: targetPluginsDir);
    expect(importRes.success, isTrue);
    expect(importRes.appSettings, isNotNull);
    expect(importRes.appSettings!['themePreset'], 'metrolist');
    expect(importRes.appSettings!['selectedPreset'], 'bassBoost');

    // Smart playlist restored
    final smartRestored = await DriftSmartPlaylistRepository(db2).all();
    expect(smartRestored.map((s) => s.id), contains('sp_late'));

    // Plugin bundle extracted to Device B's directory & installDirPath rewritten
    final pluginStore2 = DriftPluginStore(db2);
    final restoredPlugin = await pluginStore2.installed('com.example.radio');
    expect(restoredPlugin, isNotNull);
    expect(
      restoredPlugin!.installDirPath,
      '${targetPluginsDir.path}${Platform.pathSeparator}com.example.radio',
    );
    expect(
      await File('${restoredPlugin.installDirPath}/index.js').exists(),
      isTrue,
    );
    expect(
      await File('${restoredPlugin.installDirPath}/manifest.json').exists(),
      isTrue,
    );
  });
}
