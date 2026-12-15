import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

Track _track(String id, {String title = 'Track', String artist = 'Artist'}) =>
    Track(id: id, title: title, artist: artist);

void main() {
  group('Playlist', () {
    test('defaults to empty tracks and null timestamps', () {
      final p = Playlist(id: 'p1', name: 'My Mix');
      expect(p.id, 'p1');
      expect(p.name, 'My Mix');
      expect(p.tracks, isEmpty);
      expect(p.length, 0);
      expect(p.isEmpty, isTrue);
      expect(p.createdAt, isNull);
      expect(p.updatedAt, isNull);
    });

    test('copyWith replaces fields and keeps unchanged ones', () {
      final now = DateTime.utc(2026, 1, 1);
      final p = Playlist(
        id: 'p1',
        name: 'Original',
        tracks: [_track('a')],
        createdAt: now,
      );
      final copy = p.copyWith(
        name: 'Renamed',
        tracks: [_track('a'), _track('b')],
        updatedAt: now.add(const Duration(hours: 1)),
      );
      expect(copy.id, 'p1');
      expect(copy.name, 'Renamed');
      expect(copy.length, 2);
      expect(copy.createdAt, now);
      expect(copy.updatedAt, now.add(const Duration(hours: 1)));
      // Original unchanged.
      expect(p.name, 'Original');
      expect(p.length, 1);
    });

    test('equality is value-based on id, name, tracks, and timestamps', () {
      final a = Playlist(
        id: 'p1',
        name: 'Mix',
        tracks: [_track('a'), _track('b')],
      );
      final b = Playlist(
        id: 'p1',
        name: 'Mix',
        tracks: [_track('a'), _track('b')],
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);

      final differentName = Playlist(
        id: 'p1',
        name: 'Other',
        tracks: [_track('a'), _track('b')],
      );
      expect(a, isNot(differentName));

      final differentTracks = Playlist(
        id: 'p1',
        name: 'Mix',
        tracks: [_track('a')],
      );
      expect(a, isNot(differentTracks));
    });

    test('toString includes id, name, and track count', () {
      final p = Playlist(
        id: 'p1',
        name: 'Mix',
        tracks: [_track('a'), _track('b')],
      );
      expect(p.toString(), contains('p1'));
      expect(p.toString(), contains('Mix'));
      expect(p.toString(), contains('2 tracks'));
    });
  });
}
