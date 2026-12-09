import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late DriftQueueRepository repo;

  setUp(() {
    db = openMemoryDb();
    repo = DriftQueueRepository(db);
  });

  tearDown(() => db.close());

  test('returns null when no checkpoint exists', () async {
    expect(await repo.read(), isNull);
  });

  test('round-trips tracks, position, shuffle, and repeat mode', () async {
    await repo.write(
      PersistedQueue(
        tracks: [
          sampleTrack('a', title: 'A', duration: const Duration(minutes: 1)),
          sampleTrack('b', title: 'B', duration: const Duration(minutes: 2)),
          sampleTrack('c', title: 'C', duration: const Duration(minutes: 3)),
        ],
        activeIndex: 1,
        position: const Duration(seconds: 42),
        shuffleEnabled: true,
        repeatMode: RepeatMode.all,
      ),
    );

    final result = await repo.read();

    expect(result, isNotNull);
    expect(result!.tracks.map((t) => t.id), ['a', 'b', 'c']);
    expect(result.activeIndex, 1);
    expect(result.position, const Duration(seconds: 42));
    expect(result.shuffleEnabled, isTrue);
    expect(result.repeatMode, RepeatMode.all);
  });

  test('write replaces the previous checkpoint atomically', () async {
    await repo.write(
      PersistedQueue(
        tracks: [sampleTrack('a'), sampleTrack('b')],
        activeIndex: 0,
        position: Duration.zero,
      ),
    );

    await repo.write(
      PersistedQueue(
        tracks: [sampleTrack('c')],
        activeIndex: 0,
        position: const Duration(seconds: 5),
      ),
    );

    final result = await repo.read();

    expect(result!.tracks.map((t) => t.id), ['c']);
    expect(result.position, const Duration(seconds: 5));
    expect(await db.select(db.queueEntries).get(), hasLength(1));
  });

  test('clear removes the checkpoint', () async {
    await repo.write(
      PersistedQueue(
        tracks: [sampleTrack('a')],
        activeIndex: 0,
        position: Duration.zero,
      ),
    );

    await repo.clear();

    expect(await repo.read(), isNull);
  });

  test('deleting a track cascades to queue entries', () async {
    await repo.write(
      PersistedQueue(
        tracks: [sampleTrack('a'), sampleTrack('b')],
        activeIndex: 0,
        position: Duration.zero,
      ),
    );

    await (db.delete(db.tracks)..where((t) => t.id.equals('a'))).go();

    final entries = await db.select(db.queueEntries).get();
    expect(entries, hasLength(1));
    expect(entries.single.trackId, 'b');
  });
}
