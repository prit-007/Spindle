import 'package:audio_engine/src/engine/snapshot_throttler.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('emits the first snapshot immediately and coalesces the rest', () async {
    final throttler = SnapshotThrottler(
      interval: const Duration(milliseconds: 30),
    );
    addTearDown(throttler.dispose);
    final emitted = <Duration>[];
    final sub = throttler.stream.listen((s) => emitted.add(s.position));

    throttler.add(const PlaybackSnapshot(position: Duration(seconds: 1)));
    throttler.add(const PlaybackSnapshot(position: Duration(seconds: 2)));
    throttler.add(const PlaybackSnapshot(position: Duration(seconds: 3)));
    throttler.add(const PlaybackSnapshot(position: Duration(seconds: 4)));

    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sub.cancel();

    expect(emitted, [const Duration(seconds: 1), const Duration(seconds: 4)]);
  });

  test(
    'immediate snapshots bypass the pending value and reset the window',
    () async {
      final throttler = SnapshotThrottler(
        interval: const Duration(milliseconds: 30),
      );
      addTearDown(throttler.dispose);
      final emitted = <Duration>[];
      final sub = throttler.stream.listen((s) => emitted.add(s.position));

      throttler.add(const PlaybackSnapshot(position: Duration(seconds: 1)));
      throttler.add(const PlaybackSnapshot(position: Duration(seconds: 2)));
      throttler.add(
        const PlaybackSnapshot(position: Duration(seconds: 3)),
        immediate: true,
      );
      throttler.add(const PlaybackSnapshot(position: Duration(seconds: 4)));

      await Future<void>.delayed(const Duration(milliseconds: 10));
      await sub.cancel();

      expect(emitted, [const Duration(seconds: 1), const Duration(seconds: 3)]);
    },
  );

  test('dispose cancels a pending flush', () async {
    final throttler = SnapshotThrottler(
      interval: const Duration(milliseconds: 30),
    );
    final emitted = <Duration>[];
    throttler.stream.listen((s) => emitted.add(s.position));

    throttler.add(const PlaybackSnapshot(position: Duration(seconds: 1)));
    throttler.add(const PlaybackSnapshot(position: Duration(seconds: 2)));

    await throttler.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(emitted, [const Duration(seconds: 1)]);
  });
}
