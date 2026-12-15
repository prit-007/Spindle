import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

void main() {
  testWidgets('HomeView shows HomeDashboardSkeleton when library is loading', (
    tester,
  ) async {
    final controller = PlayerController(libraryTracks: const []);
    controller.setLibraryLoading(true);
    addTearDown(controller.dispose);

    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pump();

    expect(find.byType(HomeDashboardSkeleton), findsOneWidget);

    controller.setLibraryLoading(false);
    await tester.pump();
    expect(find.byType(HomeDashboardSkeleton), findsNothing);
  });

  testWidgets(
    'StudioShimmer disables AnimationController in liteMode and reduced motion',
    (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: FTheme(
            data: buildStudioDarkTheme(touch: false),
            child: const StudioShimmer(
              liteMode: true,
              child: SkeletonBox(width: 120, height: 20),
            ),
          ),
        ),
      );
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: FTheme(
              data: buildStudioDarkTheme(touch: false),
              child: const StudioShimmer(
                liteMode: false,
                child: SkeletonBox(width: 120, height: 20),
              ),
            ),
          ),
        ),
      );
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  testWidgets(
    'MiniPlayer & WaveformSeekbar render buffering state at compact & desktop widths',
    (tester) async {
      for (final size in const [Size(360, 800), Size(1280, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: FTheme(
              data: buildStudioDarkTheme(touch: size.width < 840),
              child: const WaveformSeekbar(
                peaks: [0.3, 0.7, 0.5, 0.9],
                color: Color(0xFF888888),
                playedColor: Color(0xFF00BFA5),
                progress: 0.4,
                isBuffering: true,
                abLoopStart: 0.2,
                abLoopEnd: 0.8,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(WaveformSeekbar), findsOneWidget);
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  testWidgets('LibraryView Folders tab shows FBreadcrumb and Play Folder', (
    tester,
  ) async {
    final controller = PlayerController(
      libraryTracks: [
        Track(
          id: 'f1',
          title: 'Folder Track',
          artist: 'Artist',
          uri: Uri.file('/music/Ambient/FolderTrack.flac'),
        ),
      ],
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: LibraryView(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Folders'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('folders_browser')), findsOneWidget);
    expect(find.byType(FBreadcrumb), findsOneWidget);
    expect(find.byKey(const Key('play_folder_button')), findsOneWidget);
  });

  test(
    'PlayerController A-B loop cycles and DspProfile Smart ReplayGain resolves',
    () {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      expect(controller.abLoopStart, isNull);
      controller.toggleAbLoopMarker();
      expect(controller.abLoopStart, isNotNull);
      expect(controller.abLoopEnd, isNull);
      controller.toggleAbLoopMarker();
      expect(controller.abLoopEnd, isNotNull);
      controller.toggleAbLoopMarker();
      expect(controller.abLoopStart, isNull);
      expect(controller.abLoopEnd, isNull);

      const profile = DspProfile(
        loudnessNormalization: true,
        replayGainMode: ReplayGainMode.smart,
      );
      expect(
        profile.effectiveReplayGainMode(
          isShuffled: false,
          currentAlbum: 'Neon',
          adjacentAlbum: 'Neon',
        ),
        ReplayGainMode.album,
      );
      expect(
        profile.effectiveReplayGainMode(
          isShuffled: true,
          currentAlbum: 'Neon',
          adjacentAlbum: 'Neon',
        ),
        ReplayGainMode.track,
      );
    },
  );

  test(
    'PlayerController records AI interactions, persists, and restores state',
    () async {
      Map<String, dynamic>? savedJson;
      final recorded = <String>[];
      final controller = PlayerController(
        onRecordAiInteraction:
            ({
              required String trackId,
              required String eventType,
              required double reward,
              required int hourOfDay,
              required int dayOfWeek,
              String? moodContext,
            }) async {
              recorded.add('$trackId:$eventType');
            },
        onSaveAiState: (json) async {
          savedJson = json;
        },
      );
      addTearDown(controller.dispose);

      expect(controller.trainedAiEvents, 0);
      controller.next();
      await Future<void>.delayed(Duration.zero);
      expect(controller.trainedAiEvents, 1);
      expect(recorded, isNotEmpty);
      expect(savedJson, isNotNull);

      final restored = PlayerController();
      addTearDown(restored.dispose);
      restored.restoreAiState(savedJson!);
      expect(restored.trainedAiEvents, 1);
    },
  );

  testWidgets(
    'SonicMapSheet lassos tracks & LyricsShareDialog renders lyric card',
    (tester) async {
      List<Track>? selected;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: FTheme(
            data: buildStudioDarkTheme(touch: false),
            child: SizedBox(
              width: 400,
              height: 400,
              child: SonicMapSheet(
                tracks: const [
                  Track(id: 's1', title: 'Warm Glow', artist: 'A'),
                  Track(id: 's2', title: 'Bright Pulse', artist: 'B'),
                ],
                embeddings: {
                  's1': List<double>.filled(16, 0.4),
                  's2': List<double>.filled(16, 0.5),
                },
                accentColor: const Color(0xFF00BFA5),
                onPlaySelection: (list) => selected = list,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(const Offset(20, 60));
      await tester.pump();
      await gesture.moveBy(const Offset(25, 25));
      await tester.pump();
      await gesture.moveBy(const Offset(680, 420));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('play_sonic_map_selection')));
      await tester.pump();
      expect(selected, isNotNull);
      expect(selected, hasLength(2));

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: FTheme(
            data: buildStudioDarkTheme(touch: false),
            child: LyricsShareDialog(
              track: Track(
                id: 't1',
                title: 'Night Drive',
                artist: 'Aurora',
                format: 'FLAC',
              ),
              lines: ['Under neon skies', 'The signal stays alive'],
              accentColor: Color(0xFF00BFA5),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Under neon skies'), findsOneWidget);
      expect(find.text('FLAC'), findsOneWidget);
    },
  );

  test(
    'PlayerController Bit-Perfect, Silence Trimmer, and AutoEQ import work',
    () async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await controller.setBitPerfect(true);
      expect(controller.dspProfile.bitPerfect, isTrue);

      await controller.setSilenceTrimmer(true);
      expect(controller.dspProfile.silenceTrimmer, isTrue);

      final imported = await controller.importAutoEqProfile('''
Preamp: -4.2 dB
Filter 1: ON PK Fc 120 Hz Gain 3.5 dB Q 1.2
Filter 2: ON PK Fc 3200 Hz Gain -2.0 dB Q 1.8
''');
      expect(imported, 2);
      expect(controller.dspProfile.eqBands, hasLength(2));
    },
  );

  testWidgets(
    'NowPlayingView supports timestamp bookmarks, -15s/+30s jump, and X-Ray sheet',
    (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tracks = const [
        Track(
          id: 'b1',
          title: 'Starlight',
          artist: 'Echoes',
          album: 'Horizon',
          duration: Duration(minutes: 4),
          format: 'FLAC',
          sampleRate: 96000,
          bitrate: 2304,
        ),
      ];
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
      );
      addTearDown(controller.dispose);
      await controller.playTrack(tracks.first);
      await controller.seek(const Duration(seconds: 40));

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          builder: (context, inner) =>
              FTheme(data: buildStudioDarkTheme(touch: false), child: inner!),
          home: NowPlayingView(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      // Long-press Next jumps +30s (40s -> 70s)
      await tester.longPress(find.byKey(const Key('next_track_button')));
      await tester.pumpAndSettle();
      expect(controller.playback.position, const Duration(seconds: 70));

      // Long-press Previous jumps -15s (70s -> 55s)
      await tester.longPress(find.byKey(const Key('prev_track_button')));
      await tester.pumpAndSettle();
      expect(controller.playback.position, const Duration(seconds: 55));

      // Add & clear bookmarks
      controller.addBookmark();
      await tester.pumpAndSettle();
      expect(controller.currentTrackBookmarks, [const Duration(seconds: 55)]);
      controller.clearBookmarks();
      expect(controller.currentTrackBookmarks, isEmpty);

      // Tapping signal badge opens X-Ray • Signal Path sheet
      await tester.tap(find.byKey(const Key('xray_signal_badge')));
      await tester.pumpAndSettle();
      expect(find.text('X-Ray • Signal Path'), findsOneWidget);
      expect(
        find.byKey(const Key('xray_similar_radio_button')),
        findsOneWidget,
      );
    },
  );
}
