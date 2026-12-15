import 'package:core_data/core_data.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late DriftPlaylistRepository repo;

  setUp(() {
    db = openMemoryDb();
    repo = DriftPlaylistRepository(db);
  });

  tearDown(() => db.close());

  test('allPlaylists returns empty when no playlists exist', () async {
    expect(await repo.allPlaylists(), isEmpty);
  });

  test(
    'createPlaylist creates a playlist and it appears in allPlaylists',
    () async {
      final p = await repo.createPlaylist('My Mix');
      expect(p.id, 'My Mix');
      expect(p.name, 'My Mix');
      expect(p.tracks, isEmpty);
      expect(p.createdAt, isNotNull);
      expect(p.updatedAt, isNotNull);

      final all = await repo.allPlaylists();
      expect(all, hasLength(1));
      expect(all.first.id, 'My Mix');
    },
  );

  test('createPlaylist rejects empty name', () async {
    expect(() => repo.createPlaylist(''), throwsA(isA<ArgumentError>()));
    expect(() => repo.createPlaylist('   '), throwsA(isA<ArgumentError>()));
  });

  test('createPlaylist rejects duplicate name', () async {
    await repo.createPlaylist('My Mix');
    expect(() => repo.createPlaylist('My Mix'), throwsA(isA<ArgumentError>()));
  });

  test('playlist returns null for missing id', () async {
    expect(await repo.playlist('nope'), isNull);
  });

  test('playlist returns the playlist with its tracks', () async {
    await repo.createPlaylist('My Mix');
    await repo.setTracks('My Mix', [
      sampleTrack('a', title: 'Track A'),
      sampleTrack('b', title: 'Track B'),
    ]);

    final p = await repo.playlist('My Mix');
    expect(p, isNotNull);
    expect(p!.name, 'My Mix');
    expect(p.tracks.map((t) => t.id), ['a', 'b']);
    expect(p.length, 2);
  });

  test('setTracks replaces all tracks in order', () async {
    await repo.createPlaylist('My Mix');
    await repo.setTracks('My Mix', [
      sampleTrack('a'),
      sampleTrack('b'),
      sampleTrack('c'),
    ]);

    await repo.setTracks('My Mix', [sampleTrack('z'), sampleTrack('y')]);

    final p = await repo.playlist('My Mix');
    expect(p!.tracks.map((t) => t.id), ['z', 'y']);
    expect(p.length, 2);
  });

  test('setTracks returns false for missing playlist', () async {
    expect(await repo.setTracks('nope', [sampleTrack('a')]), isFalse);
  });

  test('addTracks appends and skips duplicates', () async {
    await repo.createPlaylist('My Mix');
    await repo.setTracks('My Mix', [sampleTrack('a'), sampleTrack('b')]);

    final added = await repo.addTracks('My Mix', [
      sampleTrack('b'),
      sampleTrack('c'),
      sampleTrack('d'),
    ]);
    expect(added, 2); // b is duplicate, only c and d added

    final p = await repo.playlist('My Mix');
    expect(p!.tracks.map((t) => t.id), ['a', 'b', 'c', 'd']);
  });

  test('addTracks returns 0 when all are duplicates', () async {
    await repo.createPlaylist('My Mix');
    await repo.setTracks('My Mix', [sampleTrack('a')]);

    final added = await repo.addTracks('My Mix', [sampleTrack('a')]);
    expect(added, 0);
  });

  test('addTracks returns 0 for missing playlist', () async {
    expect(await repo.addTracks('nope', [sampleTrack('a')]), 0);
  });

  test('removeTrack removes the track and returns true', () async {
    await repo.createPlaylist('My Mix');
    await repo.setTracks('My Mix', [
      sampleTrack('a'),
      sampleTrack('b'),
      sampleTrack('c'),
    ]);

    expect(await repo.removeTrack('My Mix', 'b'), isTrue);
    final p = await repo.playlist('My Mix');
    expect(p!.tracks.map((t) => t.id), ['a', 'c']);
  });

  test('removeTrack returns false when track not in playlist', () async {
    await repo.createPlaylist('My Mix');
    await repo.setTracks('My Mix', [sampleTrack('a')]);

    expect(await repo.removeTrack('My Mix', 'nope'), isFalse);
  });

  test('reorderTrack moves a track to a new position', () async {
    await repo.createPlaylist('My Mix');
    await repo.setTracks('My Mix', [
      sampleTrack('a'),
      sampleTrack('b'),
      sampleTrack('c'),
    ]);

    expect(await repo.reorderTrack('My Mix', 2, 0), isTrue);
    final p = await repo.playlist('My Mix');
    expect(p!.tracks.map((t) => t.id), ['c', 'a', 'b']);
  });

  test('reorderTrack returns false for out-of-range indices', () async {
    await repo.createPlaylist('My Mix');
    await repo.setTracks('My Mix', [sampleTrack('a'), sampleTrack('b')]);

    expect(await repo.reorderTrack('My Mix', 0, 5), isFalse);
    expect(await repo.reorderTrack('My Mix', 5, 0), isFalse);
    expect(await repo.reorderTrack('My Mix', 0, 0), isFalse);
  });

  test('reorderTrack returns false for missing playlist', () async {
    expect(await repo.reorderTrack('nope', 0, 1), isFalse);
  });

  test('renamePlaylist changes the name and returns true', () async {
    await repo.createPlaylist('Old Name');
    expect(await repo.renamePlaylist('Old Name', 'New Name'), isTrue);

    // id stays "Old Name", only the name changed
    final p = await repo.playlist('Old Name');
    expect(p, isNotNull);
    expect(p!.name, 'New Name');

    // "New Name" as an id doesn't exist
    expect(await repo.playlist('New Name'), isNull);
  });

  test('renamePlaylist returns false for missing playlist', () async {
    expect(await repo.renamePlaylist('nope', 'new'), isFalse);
  });

  test('renamePlaylist rejects empty name', () async {
    await repo.createPlaylist('My Mix');
    expect(await repo.renamePlaylist('My Mix', ''), isFalse);
  });

  test('deletePlaylist removes the playlist and returns true', () async {
    await repo.createPlaylist('My Mix');
    await repo.setTracks('My Mix', [sampleTrack('a')]);

    expect(await repo.deletePlaylist('My Mix'), isTrue);
    expect(await repo.playlist('My Mix'), isNull);
    expect(await repo.allPlaylists(), isEmpty);
  });

  test('deletePlaylist returns false for missing playlist', () async {
    expect(await repo.deletePlaylist('nope'), isFalse);
  });

  test('allPlaylists sorts by most recently updated first', () async {
    await repo.createPlaylist('First');
    await repo.createPlaylist('Second');

    // Update 'First' by renaming it, which bumps updatedAt
    await repo.renamePlaylist('First', 'First Updated');

    final all = await repo.allPlaylists();
    expect(all.map((p) => p.name), ['First Updated', 'Second']);
  });
}
