import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late DriftLyricsRepository repo;
  late DateTime now;
  const track = Track(
    id: 't1',
    title: 'Night Drive',
    artist: 'Aurora',
    duration: Duration(minutes: 4),
  );

  const lyrics = LyricsPayload(
    hasWordSync: true,
    plainText: 'Hold the line',
    source: 'lrclib',
    lines: [
      LyricLine(
        start: Duration(seconds: 1),
        end: Duration(seconds: 3),
        text: 'Hold the line',
        words: [
          LyricWord(
            start: Duration(seconds: 1),
            end: Duration(milliseconds: 1500),
            text: 'Hold',
          ),
          LyricWord(
            start: Duration(milliseconds: 1500),
            end: Duration(seconds: 2),
            text: 'the',
          ),
          LyricWord(
            start: Duration(seconds: 2),
            end: Duration(seconds: 3),
            text: 'line',
          ),
        ],
      ),
    ],
  );

  setUp(() {
    db = openMemoryDb();
    now = DateTime.utc(2026, 1, 1, 12);
    repo = DriftLyricsRepository(db, now: () => now);
  });

  tearDown(() => db.close());

  test('round-trips a word-synced payload', () async {
    await repo.write(track, lyrics);

    final result = await repo.read(track);

    expect(result, isNotNull);
    expect(result!.hasWordSync, isTrue);
    expect(result.plainText, 'Hold the line');
    expect(result.source, 'lrclib');
    expect(result.lines, hasLength(1));
    expect(result.lines.single.text, 'Hold the line');
    expect(result.lines.single.start, const Duration(seconds: 1));
    expect(result.lines.single.words, hasLength(3));
    expect(result.lines.single.words.last.text, 'line');
    expect(
      result.lines.single.words.last.end,
      const Duration(seconds: 3),
    );
  });

  test('negative cache blocks lookups for seven days', () async {
    await repo.writeMiss(track, at: now);

    expect(await repo.read(track), isNull);

    now = now.add(const Duration(days: 6, hours: 23));
    expect(await repo.read(track), isNull);
  });

  test('expired negative cache is removed', () async {
    await repo.writeMiss(track, at: now);

    now = now.add(const Duration(days: 7, seconds: 1));

    expect(await repo.read(track), isNull);
    expect(await db.select(db.lyricsCache).get(), isEmpty);
  });

  test('writing lyrics clears a negative cache entry', () async {
    await repo.writeMiss(track, at: now);
    await repo.write(track, lyrics);

    final result = await repo.read(track);

    expect(result, isNotNull);
    expect(result!.plainText, 'Hold the line');
  });

  test('cached lyrics update the track FTS index', () async {
    final library = DriftLibraryRepository(db);
    await library.upsertTracks([track]);
    await repo.write(track, lyrics);

    final matches = await library.search('hold');

    expect(matches.map((t) => t.id), contains('t1'));
  });
}
