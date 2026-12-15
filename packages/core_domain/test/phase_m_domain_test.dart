import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test('M1: SmartPlaylistEvaluator evaluates all 7 rule types and AND combinations', () {
    final now = DateTime(2026, 6, 15);
    final tracks = [
      const Track(
        id: '1',
        title: 'Flac Recent',
        artist: 'Arijit Singh',
        genre: 'Indie',
        format: 'FLAC',
        sampleRate: 96000,
        duration: Duration(minutes: 4),
      ),
      const Track(
        id: '2',
        title: 'Mp3 Old',
        artist: 'Aurora',
        genre: 'Pop',
        format: 'MP3',
        duration: Duration(minutes: 3),
      ),
    ];
    final addedAt = {
      '1': now.subtract(const Duration(days: 3)),
      '2': now.subtract(const Duration(days: 60)),
    };

    const flacAndIndie = SmartPlaylist(
      id: 'sp1',
      name: 'Lossless Indie',
      rules: [
        SmartPlaylistRule(type: SmartPlaylistRuleType.losslessOnly),
        SmartPlaylistRule(
          type: SmartPlaylistRuleType.genreEquals,
          stringValue: 'Indie',
        ),
        SmartPlaylistRule(
          type: SmartPlaylistRuleType.addedWithinDays,
          intValue: 7,
        ),
        SmartPlaylistRule(
          type: SmartPlaylistRuleType.formatEquals,
          stringValue: 'FLAC',
        ),
        SmartPlaylistRule(
          type: SmartPlaylistRuleType.artistEquals,
          stringValue: 'Arijit',
        ),
      ],
    );
    expect(
      SmartPlaylistEvaluator.evaluate(
        flacAndIndie,
        tracks,
        addedAt: addedAt,
        now: now,
      ).map((t) => t.id),
      ['1'],
    );

    const skippedOrOld = SmartPlaylist(
      id: 'sp2',
      name: 'Forgotten Skipped',
      rules: [
        SmartPlaylistRule(
          type: SmartPlaylistRuleType.notPlayedWithinDays,
          intValue: 14,
        ),
        SmartPlaylistRule(type: SmartPlaylistRuleType.mostSkipped, intValue: 3),
      ],
    );
    final res = SmartPlaylistEvaluator.evaluate(
      skippedOrOld,
      tracks,
      now: now,
      lastPlayedAt: {'2': now.subtract(const Duration(days: 20))},
      skipCounts: {'2': 4},
    );
    expect(res.map((t) => t.id), ['2']);
  });

  test('M2: TagProposalGenerator proposes non-destructive tag cleanups', () {
    final tracks = [
      const Track(
        id: 't1',
        title: '001 (HP) Song [PagalWorld]',
        artist: 'Simon and Garfunkel feat. Guest',
        duration: Duration(minutes: 3),
      ),
      const Track(
        id: 't2',
        title: 'Clean Song',
        artist: 'Clean Artist',
        duration: Duration(minutes: 3),
      ),
    ];
    final proposals = TagProposalGenerator.generate(tracks);
    expect(proposals.length, 1);
    expect(proposals.first.trackId, 't1');
    expect(proposals.first.proposedArtist, 'Simon & Garfunkel, Guest');
    expect(proposals.first.proposedTitle, isNot(contains('PagalWorld')));
  });

  test('M4: AndroidAutoBrowseTree has 6 categories and depth <= 3', () {
    final tree = AndroidAutoBrowseTree.build(
      recentTracks: const [
        Track(
          id: 'r1',
          title: 'R1',
          artist: 'A',
          duration: Duration(minutes: 2),
        ),
      ],
      libraryTracks: const [
        Track(
          id: 'l1',
          title: 'L1',
          artist: 'A',
          album: 'Alb',
          duration: Duration(minutes: 2),
        ),
      ],
      playlists: const [Playlist(id: 'p1', name: 'P1', tracks: [])],
      smartPlaylists: const [SmartPlaylist(id: 's1', name: 'S1', rules: [])],
      radioStations: const [
        Track(
          id: 'rad1',
          title: 'SomaFM',
          artist: 'Live',
          duration: Duration.zero,
          isLiveStream: true,
        ),
      ],
    );
    expect(tree.children.length, 6);
    expect(tree.maxDepth, lessThanOrEqualTo(3));
  });

  test(
    'M5: HomeWidgetSnapshot maps PlaybackSnapshot without network calls',
    () {
      const track = Track(
        id: 'w1',
        title: 'Widget Track',
        artist: 'Artist',
        duration: Duration(minutes: 3),
      );
      final snap = HomeWidgetSnapshot.fromPlayback(
        const PlaybackSnapshot(
          trackId: 'w1',
          status: PlaybackStatus.playing,
          position: Duration(seconds: 10),
          duration: Duration(minutes: 3),
        ),
        track: track,
        hasNext: true,
      );
      expect(snap.title, 'Widget Track');
      expect(snap.isPlaying, isTrue);
      expect(snap.hasNext, isTrue);
    },
  );

  test('M6: DspProfileResolver follows album -> device -> global order', () {
    final global = DspProfile.fromPreset(EqPreset.flat);
    final device = DspProfile.fromPreset(EqPreset.bassBoost);
    final album = DspProfile.fromPreset(EqPreset.vocal);

    expect(
      DspProfileResolver.resolve(
        albumProfile: album,
        deviceProfile: device,
        globalProfile: global,
      ).source,
      DspProfileSource.album,
    );
    expect(
      DspProfileResolver.resolve(
        deviceProfile: device,
        globalProfile: global,
      ).source,
      DspProfileSource.device,
    );
    expect(
      DspProfileResolver.resolve(globalProfile: global).source,
      DspProfileSource.global,
    );
  });

  test('M8: ListeningStatsCsvExporter escapes commas, quotes, and Unicode', () {
    final csv = ListeningStatsCsvExporter.export(const [
      MonthlyListeningRow(
        month: '2026-01, "Jan"',
        playCount: 42,
        listeningMinutes: 180,
      ),
      MonthlyListeningRow(month: 'फ़रवरी', playCount: 10, listeningMinutes: 55),
    ]);
    expect(
      csv,
      'month,play_count,listening_minutes\n'
      '"2026-01, ""Jan""",42,180\n'
      'फ़रवरी,10,55\n',
    );
  });
}
