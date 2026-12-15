import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

import 'helpers.dart';

final class _FakeSecureStorage implements SecureKeyValueStorage {
  final Map<String, String> _map = <String, String>{};

  @override
  Future<void> delete({required String key}) async => _map.remove(key);

  @override
  Future<String?> read({required String key}) async => _map[key];

  @override
  Future<void> write({required String key, required String value}) async {
    _map[key] = value;
  }
}

void main() {
  test('L1: FTS5 trigram supports Gujarati and Hindi substrings while keeping Latin prefix search', () async {
    final db = openMemoryDb();
    addTearDown(db.close);
    final repo = DriftLibraryRepository(db);

    await repo.upsertTracks([
      sampleTrack('t1', title: 'કેસરિયા તેરા', artist: 'Arijit'),
      sampleTrack('t2', title: 'कबीरा मान जा', artist: 'Rekha'),
      sampleTrack('t3', title: 'Night Drive', artist: 'Aurora'),
    ]);

    final guHits = await repo.search('સરિ');
    expect(guHits.map((t) => t.id), ['t1']);

    final hiHits = await repo.search('बीर');
    expect(hiHits.map((t) => t.id), ['t2']);

    final enHits = await repo.search('nig');
    expect(enHits.map((t) => t.id), ['t3']);
  });

  test('L2: DuplicateDetector groups only identical full-file SHA-256 and never deletes files', () async {
    final dir = await Directory.systemTemp.createTemp('dup_test_');
    addTearDown(() => dir.delete(recursive: true));

    final f1 = File('${dir.path}/a.flac')
      ..writeAsBytesSync(List.filled(128, 1));
    final f2 = File('${dir.path}/b.flac')
      ..writeAsBytesSync(List.filled(128, 1));
    final f3 = File('${dir.path}/c.flac')
      ..writeAsBytesSync(List.filled(128, 2));

    final tracks = [
      Track(
        id: '1',
        title: 'A',
        artist: 'Art',
        duration: const Duration(seconds: 120),
        uri: f1.uri,
      ),
      Track(
        id: '2',
        title: 'B',
        artist: 'Art',
        duration: const Duration(seconds: 120),
        uri: f2.uri,
      ),
      Track(
        id: '3',
        title: 'C',
        artist: 'Art',
        duration: const Duration(seconds: 120),
        uri: f3.uri,
      ),
    ];

    final groups = await DuplicateDetector.findDuplicates(
      tracks,
      partialHashes: const {
        '1': 'same_partial',
        '2': 'same_partial',
        '3': 'same_partial',
      },
    );
    expect(groups.length, 1);
    expect(groups.first.tracks.map((t) => t.id).toSet(), {'1', '2'});
    expect(f1.existsSync(), isTrue);
    expect(f2.existsSync(), isTrue);
    expect(f3.existsSync(), isTrue);
  });

  test('L3: BackupRepository exports gzipped archive + M3U8, verifies checksum, and rejects corrupt files atomically', () async {
    final dir = await Directory.systemTemp.createTemp('backup_test_');
    addTearDown(() => dir.delete(recursive: true));

    final db1 = openMemoryDb();
    addTearDown(db1.close);
    final lib1 = DriftLibraryRepository(db1);
    final pl1 = DriftPlaylistRepository(db1);
    await lib1.upsertTracks([
      sampleTrack('b1', title: 'Song One', artist: 'Art'),
    ]);
    final created = await pl1.createPlaylist('Roadtrip');
    await pl1.setTracks(created.id, [
      sampleTrack('b1', title: 'Song One', artist: 'Art'),
    ]);

    final backupPath = '${dir.path}/test.mplaybackup';
    final backupRepo1 = BackupRepository(db1);
    final exp = await backupRepo1.exportToFile(backupPath);
    expect(exp.success, isTrue);
    expect(exp.metadata?.checksum, isNotNull);
    expect(File('$backupPath.m3u8').existsSync(), isTrue);
    final bytes = File(backupPath).readAsBytesSync();
    expect(bytes[0], 0x1f);
    expect(bytes[1], 0x8b);

    // Import into clean DB
    final db2 = openMemoryDb();
    addTearDown(db2.close);
    final backupRepo2 = BackupRepository(db2);
    final imp = await backupRepo2.importFromFile(backupPath);
    expect(imp.success, isTrue);
    expect((await DriftLibraryRepository(db2).allTracks()).length, 1);

    // Corrupt file -> fails cleanly and leaves existing DB untouched
    final corruptPath = '${dir.path}/corrupt.mplaybackup';
    File(corruptPath).writeAsBytesSync([0x1f, 0x8b, 0x00, 0xff]);
    final badImp = await backupRepo2.importFromFile(corruptPath);
    expect(badImp.success, isFalse);
    expect((await DriftLibraryRepository(db2).allTracks()).length, 1);
  });

  test('L4: SecureCredentialStore saves, loads, clears, and migrates legacy file store', () async {
    final dir = await Directory.systemTemp.createTemp('cred_test_');
    addTearDown(() => dir.delete(recursive: true));

    final legacyFile = File('${dir.path}/legacy.json');
    final legacy = FileCredentialStore(legacyFile);
    const creds = OpenSubsonicCredentials(
      baseUrl: 'https://music.example.org',
      username: 'user',
      token: 'tok',
      salt: 'salt',
    );
    await legacy.saveOpenSubsonic(creds);
    expect(legacyFile.existsSync(), isTrue);

    final secure = SecureCredentialStore(_FakeSecureStorage());
    final migrated = await secure.migrateFromFile(legacy);
    expect(migrated, isTrue);
    expect(legacyFile.existsSync(), isFalse);

    final loaded = await secure.loadOpenSubsonic();
    expect(loaded?.baseUrl, 'https://music.example.org');
    expect(loaded?.token, 'tok');

    await secure.clearOpenSubsonic();
    expect(await secure.loadOpenSubsonic(), isNull);
  });

  test('L5: StorageBudgetEnforcer evicts LRU cache entries and never deletes library files', () {
    final t0 = DateTime(2026, 1, 1);
    final entries = [
      StorageBudgetEntry(
        path: '/lib/song.flac',
        bytes: 500,
        lastAccessedAt: t0,
        isLibraryFile: true,
      ),
      StorageBudgetEntry(
        path: '/cache/oldest',
        bytes: 300,
        lastAccessedAt: t0.add(const Duration(minutes: 1)),
      ),
      StorageBudgetEntry(
        path: '/cache/middle',
        bytes: 300,
        lastAccessedAt: t0.add(const Duration(minutes: 2)),
      ),
      StorageBudgetEntry(
        path: '/cache/newest',
        bytes: 200,
        lastAccessedAt: t0.add(const Duration(minutes: 3)),
      ),
    ];

    final evictions = StorageBudgetEnforcer.selectEvictions(
      entries,
      limitBytes: 500,
    );
    // Total cache = 800 > 500 -> evict oldest (300) => remaining = 500 <= 500
    expect(evictions, ['/cache/oldest']);
    expect(evictions, isNot(contains('/lib/song.flac')));
  });
}
