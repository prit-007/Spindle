import 'package:core_data/core_data.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('DriftPluginStore persists installed plugins across restarts', () async {
    final db = openMemoryDb();
    addTearDown(db.close);

    final store = DriftPluginStore(db);
    await store.saveInstalled(
      const InstalledPluginRecord(
        pluginId: 'amazon',
        manifestJson:
            '{"id":"amazon","name":"Amazon Music","version":"2.3.21"}',
        installDirPath: '/plugins/amazon',
        enabled: true,
        priorityOrder: 2,
        configJson: '{"homeCountry":"IN"}',
      ),
    );
    await store.saveInstalled(
      const InstalledPluginRecord(
        pluginId: 'jiosaavn',
        manifestJson: '{"id":"jiosaavn","name":"JioSaavn","version":"1.0.10"}',
        installDirPath: '/plugins/jiosaavn',
        enabled: false,
        priorityOrder: 1,
        configJson: '{}',
      ),
    );

    // A fresh store instance simulates a cold boot over the same database.
    final reloaded = await DriftPluginStore(db).allInstalled();
    expect(reloaded, hasLength(2));
    expect(reloaded.first.pluginId, 'jiosaavn'); // priorityOrder ASC
    expect(reloaded.last.pluginId, 'amazon');
    expect(reloaded.last.installDirPath, '/plugins/amazon');
    expect(reloaded.last.enabled, isTrue);
    expect(reloaded.last.configJson, '{"homeCountry":"IN"}');
    expect(reloaded.last.manifestJson, contains('Amazon Music'));
  });

  test(
    'DriftPluginStore toggles, reorders, and removes installed plugins',
    () async {
      final db = openMemoryDb();
      addTearDown(db.close);
      final store = DriftPluginStore(db);

      for (final entry in [('a', 0), ('b', 1), ('c', 2)]) {
        await store.saveInstalled(
          InstalledPluginRecord(
            pluginId: entry.$1,
            manifestJson: '{"id":"${entry.$1}"}',
            installDirPath: '/plugins/${entry.$1}',
            priorityOrder: entry.$2,
          ),
        );
      }

      await store.setEnabled('b', false);
      expect((await store.installed('b'))!.enabled, isFalse);

      await store.setPriorityOrder(['c', 'a', 'b']);
      final ordered = await store.allInstalled();
      expect(ordered.map((p) => p.pluginId), ['c', 'a', 'b']);

      await store.removeInstalled('a');
      expect(await store.allInstalled(), hasLength(2));
      expect(await store.installed('a'), isNull);
    },
  );

  test('DriftPluginStore persists plugin repositories', () async {
    final db = openMemoryDb();
    addTearDown(db.close);
    final store = DriftPluginStore(db);

    await store.saveRepository(
      const PluginRepositoryRecord(
        url: 'https://mornye.app/registry.json',
        name: 'Mornye Extensions',
      ),
    );
    await store.saveRepository(
      const PluginRepositoryRecord(
        url: 'https://example.org/repo.json',
        name: 'Example Repo',
      ),
    );

    final repos = await DriftPluginStore(db).allRepositories();
    expect(repos, hasLength(2));
    expect(
      repos.map((r) => r.url),
      containsAll([
        'https://mornye.app/registry.json',
        'https://example.org/repo.json',
      ]),
    );

    await store.removeRepository('https://example.org/repo.json');
    expect(await store.allRepositories(), hasLength(1));
  });
}
