import 'dart:async';
import 'dart:math';

import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

Track track(String id) => Track(id: id, title: 'Title $id', artist: 'Artist');

void main() {
  group('QueueController', () {
    test('empty queue is safe', () {
      final q = QueueController();
      final s = q.snapshot;
      expect(s.isEmpty, isTrue);
      expect(s.currentTrack, isNull);
      expect(s.currentIndex, -1);
      expect(s.hasNext, isFalse);
      expect(s.hasPrevious, isFalse);
      expect(q.advance(), isNull);
      expect(q.previous(), isNull);
      expect(q.removeAt(0), isNull);
    });

    test('setQueue selects first track by default', () {
      final q = QueueController();
      q.setQueue([track('a'), track('b')]);
      expect(q.snapshot.currentTrack, track('a'));
      expect(q.snapshot.currentIndex, 0);
      expect(q.snapshot.length, 2);
    });

    test('setQueue clamps start index', () {
      final q = QueueController();
      q.setQueue([track('a'), track('b')], startIndex: 99);
      expect(q.snapshot.currentTrack, track('b'));
      q.setQueue([track('a'), track('b')], startIndex: -5);
      expect(q.snapshot.currentTrack, track('a'));
    });

    test('playAt selects a display index', () {
      final q = QueueController(
        initialTracks: [track('a'), track('b'), track('c')],
      );
      expect(q.playAt(2), track('c'));
      expect(q.snapshot.currentIndex, 2);
    });

    test('playAt ignores out-of-range indexes', () {
      final q = QueueController(initialTracks: [track('a'), track('b')]);
      expect(q.playAt(9), isNull);
      expect(q.playAt(-1), isNull);
      expect(q.snapshot.currentTrack, track('a'));
    });

    test('restore keeps the persisted display order without reshuffling', () {
      final q = QueueController();
      q.restore(
        [track('d'), track('b'), track('a'), track('c')],
        startIndex: 2,
        repeatMode: RepeatMode.all,
        shuffle: true,
      );

      expect(q.snapshot.tracks, [
        track('d'),
        track('b'),
        track('a'),
        track('c'),
      ]);
      expect(q.snapshot.currentTrack, track('a'));
      expect(q.snapshot.currentIndex, 2);
      expect(q.snapshot.repeatMode, RepeatMode.all);
      expect(q.snapshot.shuffleEnabled, isTrue);
    });

    test('advance moves to next then stops with repeat off', () {
      final q = QueueController(initialTracks: [track('a'), track('b')]);
      expect(q.advance(), track('b'));
      expect(q.snapshot.currentTrack, track('b'));
      expect(q.advance(), isNull);
      expect(q.snapshot.currentTrack, track('b'));
    });

    test('advance wraps with repeat all', () {
      final q = QueueController(
        initialTracks: [track('a'), track('b')],
        repeatMode: RepeatMode.all,
      );
      expect(q.advance(), track('b'));
      expect(q.advance(), track('a'));
    });

    test('automatic advance repeats current with repeat one', () {
      final q = QueueController(
        initialTracks: [track('a'), track('b')],
        repeatMode: RepeatMode.one,
      );
      expect(q.advance(automatic: true), track('a'));
      expect(q.snapshot.currentTrack, track('a'));
    });

    test('manual advance ignores repeat one', () {
      final q = QueueController(
        initialTracks: [track('a'), track('b')],
        repeatMode: RepeatMode.one,
      );
      expect(q.advance(automatic: false), track('b'));
    });

    test('previous moves back and stops at start with repeat off', () {
      final q = QueueController(
        initialTracks: [track('a'), track('b')],
        initialIndex: 1,
      );
      expect(q.previous(), track('a'));
      expect(q.previous(), isNull);
      expect(q.snapshot.currentTrack, track('a'));
    });

    test('previous wraps with repeat all', () {
      final q = QueueController(
        initialTracks: [track('a'), track('b')],
        repeatMode: RepeatMode.all,
      );
      expect(q.previous(), track('b'));
    });

    test('shuffle preserves current track and visits all tracks', () {
      final tracks = [for (var i = 0; i < 8; i++) track('$i')];
      final q = QueueController(
        initialTracks: tracks,
        initialIndex: 3,
        random: Random(42),
      );
      q.setShuffle(true);
      final seen = <Track>{q.snapshot.currentTrack!};
      expect(q.snapshot.currentTrack, tracks[3]);
      for (var i = 0; i < tracks.length - 1; i++) {
        seen.add(q.advance()!);
      }
      expect(seen.length, tracks.length);
      expect(q.snapshot.tracks.toSet(), tracks.toSet());
    });

    test('disabling shuffle restores original order around current', () {
      final tracks = [for (var i = 0; i < 8; i++) track('$i')];
      final q = QueueController(
        initialTracks: tracks,
        initialIndex: 3,
        random: Random(42),
      );
      q.setShuffle(true);
      q.advance();
      final current = q.snapshot.currentTrack;
      q.setShuffle(false);
      expect(q.snapshot.tracks, tracks);
      expect(q.snapshot.currentTrack, current);
    });

    test('remove current selects next, or previous when last', () {
      final tracks = [track('a'), track('b'), track('c')];
      final q = QueueController(initialTracks: tracks, initialIndex: 1);
      expect(q.removeAt(1), track('b'));
      expect(q.snapshot.currentTrack, track('c'));

      final q2 = QueueController(initialTracks: tracks, initialIndex: 2);
      expect(q2.removeAt(2), track('c'));
      expect(q2.snapshot.currentTrack, track('b'));
    });

    test('remove before current keeps the same current track', () {
      final tracks = [track('a'), track('b'), track('c')];
      final q = QueueController(initialTracks: tracks, initialIndex: 2);
      q.removeAt(0);
      expect(q.snapshot.currentTrack, track('c'));
      expect(q.snapshot.length, 2);
    });

    test('addNext inserts after current and addToEnd appends', () {
      final q = QueueController(initialTracks: [track('a'), track('c')]);
      q.addNext(track('b'));
      expect(q.snapshot.tracks, [track('a'), track('b'), track('c')]);
      q.addToEnd(track('d'));
      expect(q.snapshot.tracks, [
        track('a'),
        track('b'),
        track('c'),
        track('d'),
      ]);
    });

    test('add to empty queue selects the track', () {
      final q = QueueController();
      q.addToEnd(track('a'));
      expect(q.snapshot.currentTrack, track('a'));
      expect(q.snapshot.currentIndex, 0);
    });

    test('move reorders and keeps current track', () {
      final tracks = [track('a'), track('b'), track('c')];
      final q = QueueController(initialTracks: tracks, initialIndex: 1);
      expect(q.move(1, 2), isTrue);
      expect(q.snapshot.tracks, [track('a'), track('c'), track('b')]);
      expect(q.snapshot.currentTrack, track('b'));
    });

    test('addToEnd skips a track already queued', () {
      final q = QueueController(initialTracks: [track('a'), track('b')]);
      expect(q.addToEnd(track('b')), isFalse);
      expect(q.snapshot.tracks, [track('a'), track('b')]);
      expect(q.addToEnd(track('c')), isTrue);
      expect(q.snapshot.tracks, [track('a'), track('b'), track('c')]);
    });

    test('addNext skips a track already queued and inserts after current', () {
      final q = QueueController(
        initialTracks: [track('a'), track('b'), track('c')],
        initialIndex: 0,
      );
      expect(q.addNext(track('b')), isFalse); // already upcoming
      expect(q.snapshot.tracks, [track('a'), track('b'), track('c')]);
      expect(q.addNext(track('x')), isTrue);
      expect(q.snapshot.tracks, [
        track('a'),
        track('x'),
        track('b'),
        track('c'),
      ]);
      expect(q.snapshot.currentTrack, track('a'));
    });

    test('addNext latest plays first when stacked', () {
      final q = QueueController(initialTracks: [track('a')]);
      q.addNext(track('b'));
      q.addNext(track('c'));
      expect(q.snapshot.tracks, [track('a'), track('c'), track('b')]);
    });

    test('replaceTrack swaps in place and returns true', () {
      final q = QueueController(
        initialTracks: [track('a'), track('b'), track('c')],
        initialIndex: 1,
      );
      expect(q.replaceTrack('b', track('z')), isTrue);
      expect(q.snapshot.tracks, [track('a'), track('z'), track('c')]);
      expect(q.snapshot.currentTrack, track('z'));
    });

    test('replaceTrack drops a duplicate copy of the replacement', () {
      final q = QueueController(
        initialTracks: [track('a'), track('b'), track('c')],
      );
      expect(q.replaceTrack('a', track('c')), isTrue); // 'c' already at end
      expect(q.snapshot.tracks, [track('c'), track('b')]); // end copy dropped
      expect(q.snapshot.currentTrack, track('c'));
    });

    test('replaceTrack returns false when oldId not queued', () {
      final q = QueueController(initialTracks: [track('a')]);
      expect(q.replaceTrack('missing', track('z')), isFalse);
      expect(q.snapshot.tracks, [track('a')]);
    });

    test('emits a snapshot for each mutation', () async {
      final q = QueueController();
      final events = <QueueSnapshot>[];
      final sub = q.changes.listen(events.add);
      q.setQueue([track('a')]);
      q.setRepeatMode(RepeatMode.all);
      q.setShuffle(true);
      await Future<void>.delayed(Duration.zero);
      expect(events.length, 3);
      expect(events.last.repeatMode, RepeatMode.all);
      await sub.cancel();
      await q.close();
    });
  });
}
