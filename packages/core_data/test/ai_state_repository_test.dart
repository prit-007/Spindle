import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test(
    'DriftAiStateRepository and DriftDeviceDspRepository round-trip state',
    () async {
      final db = openMemoryDb();
      addTearDown(db.close);

      final aiRepo = DriftAiStateRepository(db);
      await aiRepo.recordEvent(
        trackId: 't1',
        eventType: 'complete',
        reward: 1.0,
        hourOfDay: 21,
        dayOfWeek: 4,
        moodContext: 'chill',
      );
      expect(await aiRepo.recentEvents(), hasLength(1));

      await aiRepo.saveModelState({
        'trainedEventCount': 7,
      }, trainedEventCount: 7);
      final loadedState = await aiRepo.loadModelState();
      expect(loadedState?['trainedEventCount'], 7);

      final dspRepo = DriftDeviceDspRepository(db);
      final profile = DspProfile.fromPreset(
        EqPreset.bassBoost,
        crossfade: const Duration(seconds: 4),
      );
      await dspRepo.saveForDevice('usb_dac', profile);
      final loadedDsp = await dspRepo.loadForDevice('usb_dac');
      expect(loadedDsp, isNotNull);
      expect(loadedDsp!.crossfade, const Duration(seconds: 4));
      expect(loadedDsp.eqBands.first.gainDb, profile.eqBands.first.gainDb);

      final scrobbleRepo = DriftScrobbleRepository(db);
      const track = Track(
        id: 's1',
        title: 'Night Drive',
        artist: 'Aurora',
        duration: Duration(minutes: 4),
      );
      await scrobbleRepo.enqueuePlay(
        track,
        playedDuration: const Duration(seconds: 30),
      );
      expect(await scrobbleRepo.pendingBatch(), isEmpty);

      await scrobbleRepo.enqueuePlay(
        track,
        playedDuration: const Duration(minutes: 3),
      );
      final batch = await scrobbleRepo.pendingBatch();
      expect(batch, hasLength(1));
      await scrobbleRepo.markSubmitted([batch.first.id]);
      expect(await scrobbleRepo.pendingBatch(), isEmpty);
    },
  );

  test('DriftAiStateRepository records and loads transitionCounts and earlySkippedTrackIds', () async {
    final db = openMemoryDb();
    addTearDown(db.close);
    final repo = DriftAiStateRepository(db);

    await repo.recordTransition(fromTrackId: 't1', toTrackId: 't2');
    await repo.recordTransition(fromTrackId: 't1', toTrackId: 't2');
    await repo.recordTransition(fromTrackId: 't1', toTrackId: 't3');
    await repo.recordEvent(
      trackId: 't_skip',
      eventType: 'early_skip',
      reward: -1.0,
      hourOfDay: 14,
      dayOfWeek: 2,
    );

    final transitions = await repo.loadTransitionCounts();
    expect(transitions['t1']?['t2'], 2);
    expect(transitions['t1']?['t3'], 1);

    final skipped = await repo.loadRecentEarlySkippedIds();
    expect(skipped, contains('t_skip'));
  });
}
