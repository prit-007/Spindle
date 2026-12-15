import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:test/test.dart';

void main() {
  test(
    'runs the backfill after the scheduled delay and tracks output',
    () async {
      var runs = 0;
      final scheduler = ArtworkBackfillScheduler(
        runBackfill: () async {
          runs++;
          return 3;
        },
      );
      addTearDown(scheduler.dispose);

      scheduler.schedule(after: const Duration(milliseconds: 10));
      expect(scheduler.isScheduled, isTrue);
      expect(runs, 0);

      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(runs, 1);
      expect(scheduler.isScheduled, isFalse);
      expect(scheduler.isRunning, isFalse);
      expect(scheduler.totalGenerated, 3);
    },
  );

  test('coalesces repeated schedule calls into a single run', () async {
    var runs = 0;
    final scheduler = ArtworkBackfillScheduler(
      runBackfill: () async {
        runs++;
        return 1;
      },
    );
    addTearDown(scheduler.dispose);

    scheduler.schedule(after: const Duration(milliseconds: 20));
    scheduler.schedule();
    scheduler.schedule(after: const Duration(milliseconds: 5));

    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(runs, 1);
    expect(scheduler.totalGenerated, 1);
  });

  test('a request during a run queues exactly one follow-up', () async {
    final gate = Completer<void>();
    var runs = 0;
    final scheduler = ArtworkBackfillScheduler(
      runBackfill: () async {
        runs++;
        if (runs == 1) {
          await gate.future;
        }
        return 1;
      },
    );
    addTearDown(scheduler.dispose);

    scheduler.schedule(after: Duration.zero);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(scheduler.isRunning, isTrue);
    expect(runs, 1);

    scheduler.schedule(after: Duration.zero);
    scheduler.schedule(after: Duration.zero);
    gate.complete();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(runs, 2);
    expect(scheduler.isRunning, isFalse);
    expect(scheduler.totalGenerated, 2);
  });

  test('swallows backfill errors and lets a later run retry', () async {
    var runs = 0;
    final scheduler = ArtworkBackfillScheduler(
      runBackfill: () async {
        runs++;
        throw StateError('unreadable cover');
      },
    );
    addTearDown(scheduler.dispose);

    expect(await scheduler.runNow(), 0);
    expect(runs, 1);

    await scheduler.runNow();
    expect(runs, 2);
    expect(scheduler.totalGenerated, 0);
  });

  test('dispose cancels a pending run', () async {
    var runs = 0;
    final scheduler = ArtworkBackfillScheduler(
      runBackfill: () async {
        runs++;
        return 1;
      },
    );

    scheduler.schedule(after: const Duration(milliseconds: 50));
    scheduler.dispose();

    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(runs, 0);
    expect(scheduler.isScheduled, isFalse);
  });
}
