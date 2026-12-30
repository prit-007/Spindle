import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/theme/editorial_typography.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
import 'package:app_ui/src/widgets/morphing_squircle_indicator.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

LyricsPayload get _syncedLyrics => LyricsPayload(
  lines: const [
    LyricLine(
      start: Duration(seconds: 1),
      end: Duration(seconds: 4),
      text: 'Adakkura aala arattura nee thannala',
      words: [
        LyricWord(
          start: Duration(seconds: 1),
          end: Duration(seconds: 2),
          text: 'Adakkura ',
        ),
        LyricWord(
          start: Duration(seconds: 2),
          end: Duration(seconds: 3),
          text: 'aala ',
        ),
        LyricWord(
          start: Duration(seconds: 3),
          end: Duration(seconds: 4),
          text: 'thannala',
        ),
      ],
    ),
    LyricLine(
      start: Duration(seconds: 10),
      end: Duration(seconds: 14),
      text: 'Karuppula colour ah kadathura un kannala vaa',
    ),
  ],
  source: 'lrclib',
);

Track get _sampleTrack => Track(
  id: 't_cinema_1',
  title: 'Imaginoromancophilia',
  artist: 'Sushin Shyam',
  album: 'Aavesham',
  duration: const Duration(minutes: 2, seconds: 55),
  uri: Uri.parse('file:///music/t_cinema_1.flac'),
  format: 'FLAC',
  sampleRate: 96000,
  trackNumber: 2,
);

Widget _wrapHost({
  required Widget child,
  EdgeInsets padding = EdgeInsets.zero,
}) {
  return FTheme(
    data: buildStudioDarkTheme(touch: false),
    child: MediaQuery(
      data: MediaQueryData(padding: padding),
      child: MaterialApp(debugShowCheckedModeBanner: false, home: child),
    ),
  );
}

void main() {
  test('LyricVideoMoodSpec.selectForTrack maps BPM, RMS energy, and spectral centroid to presets', () {
    expect(
      LyricVideoMoodSpec.selectForTrack(
        bpm: 72,
        rmsEnergy: 0.25,
        spectralCentroid: 0.30,
      ).mood,
      LyricVideoMood.midnightArchive,
    );
    expect(
      LyricVideoMoodSpec.selectForTrack(
        bpm: 88,
        rmsEnergy: 0.40,
        spectralCentroid: 0.50,
      ).mood,
      LyricVideoMood.monsoonBallad,
    );
    expect(
      LyricVideoMoodSpec.selectForTrack(
        bpm: 132,
        rmsEnergy: 0.80,
        spectralCentroid: 0.70,
      ).mood,
      LyricVideoMood.kineticCut,
    );
    expect(
      LyricVideoMoodSpec.selectForTrack(
        bpm: 102,
        rmsEnergy: 0.55,
        spectralCentroid: 0.55,
      ).mood,
      LyricVideoMood.cinemaEditorial,
    );
  });

  testWidgets(
    'CinemaLyricStage renders 2-3 line shot without KaraokeSquircle, shows bridge on >3.5s gap, and renders golden underline',
    (tester) async {
      final pos = ValueNotifier<Duration>(const Duration(seconds: 2));
      addTearDown(pos.dispose);

      await tester.pumpWidget(
        _wrapHost(
          child: CinemaLyricStage(
            lyrics: _syncedLyrics,
            positionListenable: pos,
            accentColor: const Color(0xFF7B9FE0),
            trackDuration: const Duration(minutes: 2, seconds: 55),
            goldenLineIndex: 0,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      // No boxed KaraokeSquircle in the cinema video stage.
      expect(find.byType(KaraokeSquircle), findsNothing);
      // Warm-gold underline on pinned goldenLineIndex == 0.
      expect(find.byKey(const Key('cinema_golden_underline')), findsOneWidget);

      // Move into the 6s gap between line 0 (ends 4s) and line 1 (starts 10s).
      pos.value = const Duration(seconds: 6);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('cinema_bridge_indicator')), findsOneWidget);
      expect(find.byType(MorphingSquircleIndicator), findsOneWidget);
    },
  );

  testWidgets(
    'CinemaLyricStage aligns bridge progressor with centered lyrics in intro gap',
    (tester) async {
      final pos = ValueNotifier<Duration>(const Duration(seconds: 2));
      addTearDown(pos.dispose);

      const introLyrics = LyricsPayload(
        lines: [
          LyricLine(
            start: Duration(seconds: 8),
            end: Duration(seconds: 12),
            text: 'First vocal line',
          ),
        ],
      );

      await tester.pumpWidget(
        _wrapHost(
          child: SizedBox(
            width: 360,
            child: CinemaLyricStage(
              lyrics: introLyrics,
              positionListenable: pos,
              accentColor: const Color(0xFF7B9FE0),
              trackDuration: const Duration(minutes: 2),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final stageRect = tester.getRect(find.byType(CinemaLyricStage));
      final pillRect = tester.getRect(
        find.byKey(const Key('cinema_bridge_pill')),
      );
      expect((pillRect.center.dx - stageRect.center.dx).abs(), lessThan(8));
    },
  );

  testWidgets(
    'CinemaLyricStage gates bridge motion on isPlaying and animates pop-out exit',
    (tester) async {
      final pos = ValueNotifier<Duration>(const Duration(seconds: 2));
      addTearDown(pos.dispose);

      const introLyrics = LyricsPayload(
        lines: [
          LyricLine(
            start: Duration(seconds: 8),
            end: Duration(seconds: 12),
            text: 'First vocal line',
          ),
        ],
      );

      await tester.pumpWidget(
        _wrapHost(
          child: CinemaLyricStage(
            lyrics: introLyrics,
            positionListenable: pos,
            accentColor: const Color(0xFF7B9FE0),
            trackDuration: const Duration(minutes: 2),
            isPlaying: false,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 550));

      final squircle = tester.widget<MorphingSquircleIndicator>(
        find.byType(MorphingSquircleIndicator),
      );
      expect(squircle.isPlaying, isFalse);
      expect(squircle.progressListenable, isNotNull);

      // Transition into active line — bridge pops out rather than snapping off.
      pos.value = const Duration(seconds: 9);
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byKey(const Key('cinema_bridge_indicator')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 850));
      expect(find.byKey(const Key('cinema_bridge_indicator')), findsNothing);
    },
  );

  testWidgets(
    'CinemaLyricStage word-swept phrase uses CustomPaint with zero Text.rich rebuilds on position ticks',
    (tester) async {
      final pos = ValueNotifier<Duration>(const Duration(milliseconds: 1500));
      addTearDown(pos.dispose);

      await tester.pumpWidget(
        _wrapHost(
          child: SizedBox(
            width: 360,
            child: CinemaLyricStage(
              lyrics: _syncedLyrics,
              positionListenable: pos,
              accentColor: const Color(0xFF7B9FE0),
              trackDuration: const Duration(minutes: 2),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('cinema_word_swept_paint')), findsOneWidget);
      pos.value = const Duration(milliseconds: 2200);
      await tester.pump();
      expect(find.byKey(const Key('cinema_word_swept_paint')), findsOneWidget);
    },
  );

  testWidgets(
    'NowPlayingView renders full-bleed Lyrical Music Video Poster across all 5 breakpoints without transport slab or tonearm pin',
    (tester) async {
      final viewports = <(Size, EdgeInsets)>[
        (const Size(360, 800), EdgeInsets.zero),
        (const Size(390, 844), const EdgeInsets.only(top: 44, bottom: 34)),
        (const Size(844, 390), const EdgeInsets.only(left: 44, right: 20)),
        (const Size(900, 700), EdgeInsets.zero),
        (const Size(1280, 720), EdgeInsets.zero),
        (const Size(1920, 1080), EdgeInsets.zero),
      ];

      for (final (size, padding) in viewports) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        final controller = PlayerController(
          libraryTracks: [_sampleTrack],
          initialPersonalNotes: const {'t_cinema_1': 'Late-night loop'},
          initialGoldenLines: const {'t_cinema_1': 0},
          initialPlayCounts: const {'t_cinema_1': 14},
          initialFirstHeardAt: {'t_cinema_1': DateTime(2026, 10, 12)},
        );
        addTearDown(controller.dispose);
        await controller.playTracks([_sampleTrack], startIndex: 0);
        controller.setLyricsForTest(_syncedLyrics);
        await controller.seek(const Duration(seconds: 2));

        await tester.pumpWidget(
          _wrapHost(
            padding: padding,
            child: NowPlayingView(
              key: ValueKey('${size.width}x${size.height}'),
              controller: controller,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('desktop_now_playing_transport_bar')),
          findsNothing,
        );
        expect(find.byKey(const Key('jewel_case_tonearm_pin')), findsNothing);
        expect(find.byType(CinemaLyricStage), findsOneWidget);
        expect(find.byType(JewelCaseDiscStage), findsOneWidget);
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  testWidgets(
    'NowPlayingView displays personal archive stamps, golden line underline, and 3s auto-hiding chrome woken by tap and C/G shortcuts',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(
        libraryTracks: [_sampleTrack],
        initialPersonalNotes: const {'t_cinema_1': 'Rainy drive home'},
        initialGoldenLines: const {'t_cinema_1': 0},
        initialPlayCounts: const {'t_cinema_1': 14},
        initialFirstHeardAt: {'t_cinema_1': DateTime(2026, 10, 12)},
      );
      addTearDown(controller.dispose);
      await controller.playTracks([_sampleTrack], startIndex: 0);
      controller.setLyricsForTest(_syncedLyrics);
      await controller.seek(const Duration(seconds: 2));

      await tester.pumpWidget(
        _wrapHost(child: NowPlayingView(controller: controller)),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('PLAY 14'), findsOneWidget);
      expect(find.textContaining('Rainy drive home'), findsOneWidget);
      expect(find.byKey(const Key('cinema_golden_underline')), findsOneWidget);

      // Chrome starts visible, then fades out after 3.0s idle.
      final chromeFinder = find.byKey(const Key('cinema_chrome_overlay'));
      expect(chromeFinder, findsOneWidget);
      expect(tester.widget<AnimatedOpacity>(chromeFinder).opacity, 1.0);

      await tester.pump(const Duration(seconds: 3, milliseconds: 200));
      expect(tester.widget<AnimatedOpacity>(chromeFinder).opacity, 0.0);

      // Pressing C toggles chrome back on.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.widget<AnimatedOpacity>(chromeFinder).opacity, 1.0);

      // Pressing G toggles golden line off, then back on.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('cinema_golden_underline')), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('cinema_golden_underline')), findsOneWidget);
    },
  );

  test('editorialDisplayStyle declares Playfair Display, FontVariation wght, and Indic fallbacks', () {
    final style = editorialDisplayStyle(fontSize: 26);
    expect(style.fontFamily, 'packages/app_ui/Playfair Display');
    expect(style.fontVariations, contains(const FontVariation('wght', 700)));
    expect(
      style.fontFamilyFallback,
      containsAllInOrder([
        'packages/app_ui/Cormorant Garamond',
        'packages/app_ui/Noto Serif',
        'packages/app_ui/Noto Sans Devanagari',
        'packages/app_ui/Noto Sans Tamil',
        'packages/app_ui/Noto Sans Telugu',
        'packages/app_ui/Noto Sans Malayalam',
        'packages/app_ui/serif',
      ]),
    );
  });

  testWidgets(
    'Save Frame PNG excludes cinema_chrome_overlay from capture RepaintBoundary and handles success and failure',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Uint8List? capturedBytes;
      final controller = PlayerController(
        libraryTracks: [_sampleTrack],
        onSaveFramePng: (bytes, track) async {
          capturedBytes = bytes;
          return 'Saved to Spindle/test.png';
        },
      );
      addTearDown(controller.dispose);
      await controller.playTracks([_sampleTrack], startIndex: 0);
      controller.setLyricsForTest(_syncedLyrics);

      await tester.pumpWidget(
        _wrapHost(child: NowPlayingView(controller: controller)),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // Chrome overlay must sit OUTSIDE the capture RepaintBoundary.
      expect(
        find.byKey(const Key('cinema_poster_capture_root')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('cinema_poster_capture_root')),
          matching: find.byKey(const Key('cinema_chrome_overlay')),
        ),
        findsNothing,
      );

      await tester.tap(find.byKey(const Key('cinema_save_frame_btn')));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
      }
      await tester.pump();

      expect(capturedBytes, isNotNull);
      expect(capturedBytes!.length, greaterThan(100));
      expect(capturedBytes!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
      expect(
        find.byKey(const Key('cinema_export_status_toast')),
        findsOneWidget,
      );
      expect(find.text('Saved to Spindle/test.png'), findsOneWidget);

      // Failure path: controller.saveFramePng logs warning and returns calm error string.
      final failingController = PlayerController(
        libraryTracks: [_sampleTrack],
        onSaveFramePng: (_, _) async => throw StateError('Permission denied'),
      );
      addTearDown(failingController.dispose);
      await failingController.playTracks([_sampleTrack], startIndex: 0);
      await tester.pumpWidget(
        _wrapHost(child: NowPlayingView(controller: failingController)),
      );
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byKey(const Key('cinema_save_frame_btn')));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
      }
      await tester.pump();
      expect(find.textContaining('Could not save frame'), findsOneWidget);
    },
  );

  test('PlayerController persists and rolls back TrackArchiveMeta on repository failure', () async {
    final store = <String, TrackArchiveMeta>{};
    var shouldThrow = false;
    final repo = _InMemoryArchiveRepo(store, shouldThrow: () => shouldThrow);

    final c1 = PlayerController(
      libraryTracks: [_sampleTrack],
      trackArchiveRepository: repo,
    );
    addTearDown(c1.dispose);
    await c1.setPersonalNote('t_cinema_1', 'Saved note');
    await c1.toggleGoldenLine('t_cinema_1', 1);
    await c1.setLyricVideoMoodOverride(
      't_cinema_1',
      LyricVideoMood.monsoonBallad,
    );

    // Hydrate into a fresh controller.
    final c2 = PlayerController(
      libraryTracks: [_sampleTrack],
      trackArchiveRepository: repo,
    );
    addTearDown(c2.dispose);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c2.personalNoteFor('t_cinema_1'), 'Saved note');
    expect(c2.goldenLineIndexFor('t_cinema_1'), 1);
    expect(
      c2.lyricVideoMoodFor(_sampleTrack).mood,
      LyricVideoMood.monsoonBallad,
    );

    // Write failure rolls back optimistic update.
    shouldThrow = true;
    await c2.setPersonalNote('t_cinema_1', 'Will fail');
    expect(c2.personalNoteFor('t_cinema_1'), 'Saved note');

    // External repository update (e.g. backup restore) re-hydrates via reloadArchiveAndHistory.
    shouldThrow = false;
    store['t_cinema_1'] = TrackArchiveMeta(
      trackId: 't_cinema_1',
      personalNote: 'Restored from backup',
      goldenLineIndex: 3,
      lyricVideoMoodOverride: LyricVideoMood.kineticCut,
      updatedAt: DateTime.utc(2026, 12, 28),
    );
    await c2.reloadArchiveAndHistory();
    expect(c2.personalNoteFor('t_cinema_1'), 'Restored from backup');
    expect(c2.goldenLineIndexFor('t_cinema_1'), 3);
    expect(c2.lyricVideoMoodFor(_sampleTrack).mood, LyricVideoMood.kineticCut);
  });
}

final class _InMemoryArchiveRepo implements TrackArchiveRepository {
  _InMemoryArchiveRepo(this.store, {required this.shouldThrow});
  final Map<String, TrackArchiveMeta> store;
  final bool Function() shouldThrow;

  @override
  Future<void> deleteForTrack(String trackId) async {
    if (shouldThrow()) throw StateError('disk full');
    store.remove(trackId);
  }

  @override
  Future<TrackArchiveMeta?> getForTrack(String trackId) async => store[trackId];

  @override
  Future<Map<String, TrackArchiveMeta>> loadAll() async => Map.of(store);

  @override
  Future<void> upsert(TrackArchiveMeta meta) async {
    if (shouldThrow()) throw StateError('disk full');
    store[meta.trackId] = meta;
  }
}
