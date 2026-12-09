import 'package:test/test.dart';

import 'package:core_domain/core_domain.dart';

Track track({
  String id = '1',
  String title = 'Title',
  String artist = 'Artist',
  String? composer,
  String? genre,
  int? year,
  int? trackNumber,
  int? discNumber,
  int? bitrate,
  int? sampleRate,
  String? format,
  String sourceId = 'local',
}) =>
    Track(
      id: id,
      title: title,
      artist: artist,
      composer: composer,
      genre: genre,
      year: year,
      trackNumber: trackNumber,
      discNumber: discNumber,
      bitrate: bitrate,
      sampleRate: sampleRate,
      format: format,
      sourceId: sourceId,
      uri: Uri.file('/music/$id.flac'),
    );

void main() {
  group('Track', () {
    test('equality is by id and sourceId, other fields ignored', () {
      expect(
        track(id: 'a', title: 'One', composer: 'C1'),
        track(id: 'a', title: 'Two', composer: 'C2'),
      );
    });

    test('different sourceId is not equal even with same id', () {
      expect(
        track(id: 'a', sourceId: 'local'),
        isNot(equals(track(id: 'a', sourceId: 'tidal'))),
      );
    });

    test('stores rich metadata fields', () {
      final t = track(
        id: 'a',
        composer: 'Ludwig van Beethoven',
        genre: 'Classical',
        year: 1808,
        trackNumber: 5,
        discNumber: 1,
        bitrate: 1411,
        sampleRate: 44100,
        format: 'flac',
      );

      expect(t.composer, 'Ludwig van Beethoven');
      expect(t.genre, 'Classical');
      expect(t.year, 1808);
      expect(t.trackNumber, 5);
      expect(t.discNumber, 1);
      expect(t.bitrate, 1411);
      expect(t.sampleRate, 44100);
      expect(t.format, 'flac');
    });

    test('metadata fields default to null', () {
      final t = track(id: 'a');
      expect(t.composer, isNull);
      expect(t.genre, isNull);
      expect(t.year, isNull);
      expect(t.trackNumber, isNull);
      expect(t.discNumber, isNull);
      expect(t.bitrate, isNull);
      expect(t.sampleRate, isNull);
      expect(t.format, isNull);
      expect(t.secondaryColor, isNull);
      expect(t.waveformPeaks, isNull);
    });

    test('stores waveformPeaks and secondaryColor', () {
      const t = Track(
        id: 'w1',
        title: 'Wave',
        artist: 'Artist',
        secondaryColor: 0xFF38BDF8,
        waveformPeaks: [0.2, 0.8, 0.5],
      );
      expect(t.secondaryColor, 0xFF38BDF8);
      expect(t.waveformPeaks, [0.2, 0.8, 0.5]);
    });
  });
}
