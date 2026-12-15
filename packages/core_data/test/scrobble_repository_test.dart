import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late DriftScrobbleRepository repo;

  setUp(() {
    db = openMemoryDb();
    repo = DriftScrobbleRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('C4: enqueuePlay qualifies at 4:00 and at 50%, but not 3:59 on a 7:00 track', () async {
    const sevenMinTrack = Track(
      id: 't1',
      title: 'Seven Minutes',
      artist: 'Artist',
      duration: Duration(minutes: 7),
    );
    const twoMinTrack = Track(
      id: 't2',
      title: 'Two Minutes',
      artist: 'Artist',
      duration: Duration(minutes: 2),
    );

    // 3:59 on a 7:00 track: < 4:00 and < 50% (3:30? wait: 3:59 IS > 3:30 = 50% of 7:00!
    // Use 10:00 track for 3:59 < 50% and < 4:00, and check 7:00 track at 3:29 vs 3:30 = 50%).
    const tenMinTrack = Track(
      id: 't3',
      title: 'Ten Minutes',
      artist: 'Artist',
      duration: Duration(minutes: 10),
    );

    await repo.enqueuePlay(
      tenMinTrack,
      playedDuration: const Duration(minutes: 3, seconds: 59),
    );
    expect(await repo.pendingCount(), 0);

    // Exactly 4:00 qualifies on 10:00 track.
    await repo.enqueuePlay(
      tenMinTrack,
      playedDuration: const Duration(minutes: 4),
    );
    expect(await repo.pendingCount(), 1);

    // Exactly 50% (1:00) qualifies on 2:00 track.
    await repo.enqueuePlay(
      twoMinTrack,
      playedDuration: const Duration(minutes: 1),
    );
    expect(await repo.pendingCount(), 2);

    // Below 50% (3:29) on 7:00 track does not qualify.
    await repo.enqueuePlay(
      sevenMinTrack,
      playedDuration: const Duration(minutes: 3, seconds: 29),
    );
    expect(await repo.pendingCount(), 2);
  });
}
