import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test('N3: QueueController & PlaybackCoordinator restore checkpoint parked (not playing)', () async {
    final t1 = Track(
      id: '1',
      title: 'One',
      artist: 'A',
      duration: const Duration(minutes: 3),
      uri: Uri.parse('file:///one.flac'),
    );
    final t2 = Track(
      id: '2',
      title: 'Two',
      artist: 'B',
      duration: const Duration(minutes: 4),
      uri: Uri.parse('file:///two.flac'),
    );

    final repo = _MemoryQueueRepo(
      PersistedQueue(
        tracks: [t1, t2],
        activeIndex: 1,
        position: const Duration(seconds: 45),
      ),
    );
    final restored = QueueController(initialTracks: [t1, t2], initialIndex: 1);
    addTearDown(restored.close);

    final coordinator = PlaybackCoordinator(
      queue: restored,
      engine: _NoopEngine(),
      queueRepository: repo,
    );
    await coordinator.restore();

    expect(restored.currentTrack?.id, '2');
    expect(restored.snapshot.tracks.length, 2);
    expect(coordinator.currentState.status, isNot(PlaybackStatus.playing));
    await coordinator.dispose();
  });
}

final class _MemoryQueueRepo implements QueueRepository {
  _MemoryQueueRepo(this._saved);
  PersistedQueue? _saved;

  @override
  Future<void> clear() async => _saved = null;

  @override
  Future<PersistedQueue?> read() async => _saved;

  @override
  Future<void> write(PersistedQueue queue) async => _saved = queue;
}

final class _NoopEngine implements AudioEngine {
  @override
  PlaybackSnapshot get currentState => const PlaybackSnapshot.idle();

  @override
  Future<void> dispose() async {}

  @override
  Future<void> loadQueue(
    List<AudioSourceItem> items, {
    int initialIndex = 0,
    Duration startAt = Duration.zero,
  }) async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> setAudioOutputDevice(String? deviceId) async {}

  @override
  Future<void> setDspChain(DspProfile profile) async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> prepareNextSource(AudioSourceItem item) async {}

  @override
  Future<void> skipToNext({
    bool automatic = true,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {}

  @override
  Future<void> skipToPrevious() async {}

  @override
  Future<void> stop() async {}

  @override
  Stream<PlaybackSnapshot> get stateStream => const Stream.empty();
}
