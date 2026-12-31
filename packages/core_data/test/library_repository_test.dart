import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repo;

  setUp(() {
    db = openMemoryDb();
    repo = DriftLibraryRepository(db);
  });

  tearDown(() => db.close());

  test('upsertTracks persists and maps domain entities', () async {
    final uri = Uri.parse('file:///music/night-drive.flac');
    await repo.upsertTracks([
      sampleTrack(
        't1',
        title: 'Night Drive',
        artist: 'Aurora',
        album: 'Neon',
        duration: const Duration(minutes: 4, seconds: 12),
        uri: uri,
      ),
    ]);

    final tracks = await repo.allTracks();

    expect(tracks, hasLength(1));
    expect(tracks.single.id, 't1');
    expect(tracks.single.sourceId, 'local');
    expect(tracks.single.title, 'Night Drive');
    expect(tracks.single.artist, 'Aurora');
    expect(tracks.single.album, 'Neon');
    expect(tracks.single.duration, const Duration(minutes: 4, seconds: 12));
    expect(tracks.single.uri, uri);
  });

  test('upsert updates existing rows and preserves indexer columns', () async {
    await repo.upsertTracks([sampleTrack('t1', title: 'Old Title')]);

    await (db.update(db.tracks)..where((t) => t.id.equals('t1'))).write(
      TracksCompanion(
        mtimeMs: const Value(123),
        byteSize: const Value(456),
        audioHash: const Value('hash'),
        waveformPeaks: Value(Uint8List.fromList([7, 8, 9])),
      ),
    );

    await repo.upsertTracks([
      sampleTrack('t1', title: 'New Title', album: 'Updated'),
    ]);

    final rows = await db.select(db.tracks).get();
    expect(rows, hasLength(1));
    expect(rows.single.title, 'New Title');
    expect(rows.single.album, 'Updated');
    expect(rows.single.mtimeMs, 123);
    expect(rows.single.byteSize, 456);
    expect(rows.single.audioHash, 'hash');
    expect(rows.single.waveformPeaks, [7, 8, 9]);
  });

  test('search finds title, artist, and album prefixes', () async {
    await repo.upsertTracks([
      sampleTrack(
        't1',
        title: 'Thunderstruck',
        artist: 'AC/DC',
        album: 'The Razors Edge',
      ),
      sampleTrack('t2', title: 'Night Drive', artist: 'Aurora', album: 'Neon'),
    ]);

    expect((await repo.search('thunder')).map((t) => t.id), contains('t1'));
    expect((await repo.search('aurora')).map((t) => t.id), contains('t2'));
    expect((await repo.search('neon')).map((t) => t.id), contains('t2'));
  });

  test('search escapes FTS syntax and punctuation', () async {
    await repo.upsertTracks([
      sampleTrack('t1', title: 'AC/DC Live', artist: 'AC/DC'),
      sampleTrack('t2', title: 'Song (feat. X)', artist: 'Band'),
    ]);

    expect((await repo.search('AC/DC')).map((t) => t.id), contains('t1'));
    expect((await repo.search('(feat. X)')).map((t) => t.id), contains('t2'));
    expect(await repo.search('"'), isEmpty);
    expect(await repo.search('   '), isEmpty);
    expect(await repo.search('OR AND NEA*'), isEmpty);
  });

  test('search respects the limit', () async {
    await repo.upsertTracks([
      sampleTrack('t1', title: 'Echo One'),
      sampleTrack('t2', title: 'Echo Two'),
      sampleTrack('t3', title: 'Echo Three'),
    ]);

    expect(await repo.search('echo', limit: 2), hasLength(2));
  });

  test('removeTrack deletes the track and its FTS row', () async {
    await repo.upsertTracks([sampleTrack('t1', title: 'Gone Soon')]);

    await repo.removeTrack('t1');

    expect(await repo.allTracks(), isEmpty);
    expect(await repo.search('gone'), isEmpty);
  });

  test('upsertTracks round-trips waveformPeaks and secondaryColor', () async {
    await repo.upsertTracks([
      const Track(
        id: 'w1',
        title: 'Peak Track',
        artist: 'Artist',
        dominantColor: 0xFFF59E0B,
        secondaryColor: 0xFF38BDF8,
        waveformPeaks: [0.0, 0.5, 1.0],
      ),
    ]);

    final loaded = (await repo.allTracks()).single;
    expect(loaded.dominantColor, 0xFFF59E0B);
    expect(loaded.secondaryColor, 0xFF38BDF8);
    expect(loaded.waveformPeaks, hasLength(3));
    expect(loaded.waveformPeaks![0], closeTo(0.0, 0.01));
    expect(loaded.waveformPeaks![1], closeTo(0.5, 0.01));
    expect(loaded.waveformPeaks![2], closeTo(1.0, 0.01));
  });

  test(
    'updateTrackDuration heals zero-duration rows without touching metadata',
    () async {
      await repo.upsertTracks([
        sampleTrack('t1', title: 'Unknown', duration: Duration.zero),
      ]);

      await repo.updateTrackDuration(
        't1',
        const Duration(minutes: 3, seconds: 14),
      );

      final loaded = (await repo.allTracks()).single;
      expect(loaded.id, 't1');
      expect(loaded.title, 'Unknown');
      expect(loaded.duration, const Duration(minutes: 3, seconds: 14));
    },
  );

  test('updateTrackDuration ignores non-positive or missing ids', () async {
    await repo.upsertTracks([
      sampleTrack('t1', duration: const Duration(seconds: 5)),
    ]);

    await repo.updateTrackDuration('t1', Duration.zero);
    await repo.updateTrackDuration('missing', const Duration(seconds: 9));

    final loaded = (await repo.allTracks()).single;
    expect(loaded.duration, const Duration(seconds: 5));
  });

  test(
    'updateTrackPalette persists dominantColor and secondaryColor',
    () async {
      await repo.upsertTracks([sampleTrack('t1')]);

      await repo.updateTrackPalette(
        't1',
        0xFF1A2B3C,
        secondaryColor: 0xFF4D5E6F,
      );

      final loaded = (await repo.allTracks()).single;
      expect(loaded.dominantColor, 0xFF1A2B3C);
      expect(loaded.secondaryColor, 0xFF4D5E6F);
    },
  );

  test(
    'upsertTracks replaces stale row when uri matches a different track id',
    () async {
      final sharedUri = Uri.parse('file:///storage/emulated/0/Music/song.mp3');
      await repo.upsertTracks([
        Track(
          id: 'old_download_id',
          sourceId: 'local',
          uri: sharedUri,
          title: 'Old Title',
          artist: 'Artist',
        ),
      ]);

      await repo.upsertTracks([
        Track(
          id: '/storage/emulated/0/Music/song.mp3',
          sourceId: 'local',
          uri: sharedUri,
          title: 'Scanned Title',
          artist: 'Artist',
        ),
      ]);

      final all = await repo.allTracks();
      expect(all, hasLength(1));
      expect(all.single.id, '/storage/emulated/0/Music/song.mp3');
      expect(all.single.title, 'Scanned Title');
    },
  );
}
