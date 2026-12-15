import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test(
    'MultiArtistParser splits featured artists while protecting canonical duos',
    () {
      expect(MultiArtistParser.parse('Simon & Garfunkel'), [
        'Simon & Garfunkel',
      ]);
      expect(MultiArtistParser.parse('AC/DC'), ['AC/DC']);
      expect(
        MultiArtistParser.parse(
          'Above & Beyond feat. Zoe Johnston & Richard Bedford',
        ),
        ['Above & Beyond', 'Zoe Johnston', 'Richard Bedford'],
      );
      expect(
        MultiArtistParser.parse(
          'Anirudh Ravichander ft. Jonita Gandhi, Brodha V',
        ),
        ['Anirudh Ravichander', 'Jonita Gandhi', 'Brodha V'],
      );
    },
  );

  test('CueSheetParser parses single-file archival rips into virtual track intervals', () {
    const cue = '''
REM GENRE Electronic
PERFORMER "Daft Punk"
TITLE "Discovery"
FILE "Discovery.flac" WAVE
  TRACK 01 AUDIO
    TITLE "One More Time"
    INDEX 01 00:00:00
  TRACK 02 AUDIO
    TITLE "Aerodynamic"
    PERFORMER "Daft Punk & Friends"
    INDEX 01 05:20:37
  TRACK 03 AUDIO
    TITLE "Digital Love"
    INDEX 01 08:47:00
''';
    final tracks = CueSheetParser.parse(cue);
    expect(tracks, hasLength(3));
    expect(tracks[0].trackNumber, 1);
    expect(tracks[0].title, 'One More Time');
    expect(tracks[0].performer, 'Daft Punk');
    expect(tracks[0].start, Duration.zero);
    expect(tracks[0].end, tracks[1].start);

    expect(tracks[1].performer, 'Daft Punk & Friends');
    expect(tracks[1].start.inSeconds, 320);
    expect(tracks[1].end, tracks[2].start);
    expect(tracks[2].end, isNull);
  });

  test(
    'HlcTimestamp and OrSet merge offline edits deterministically via JSONL',
    () {
      const phoneClock = HlcTimestamp(
        wallMs: 1000,
        counter: 0,
        nodeId: 'phone',
      );
      const desktopClock = HlcTimestamp(
        wallMs: 950,
        counter: 2,
        nodeId: 'desktop',
      );

      final t1 = phoneClock.tick(1000);
      final t2 = desktopClock.receive(t1, 980);
      expect(t2.wallMs, 1000);
      expect(t2.counter, greaterThan(t1.counter));
      expect(t2.compareTo(t1), greaterThan(0));

      final phoneSet = OrSet<String>();
      phoneSet.add('track-a', t1.serialize());
      phoneSet.add('track-b', t1.tick(1001).serialize());

      final desktopSet = OrSet<String>();
      desktopSet.merge(
        OrSet.fromJsonLines(phoneSet.toJsonLines((v) => v), (v) => v),
      );
      desktopSet.remove('track-a');
      desktopSet.add('track-c', t2.serialize());

      phoneSet.merge(desktopSet);
      expect(phoneSet.elements, {'track-b', 'track-c'});
    },
  );

  test('MetadataCleaner strips website names, brackets, extensions, and track numbers', () {
    expect(
      MetadataCleaner.clean('01_Starlight_(PagalWorld.com)_[320kbps].mp3'),
      'Starlight',
    );
    expect(
      MetadataCleaner.clean(
        'Aurora (www.SongsPK.info) {FLAC} - DownloadMing.SE',
      ),
      'Aurora',
    );
  });
}
