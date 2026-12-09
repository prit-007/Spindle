import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/search_view.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: false);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, inner) => FTheme(data: theme, child: inner!),
    home: child,
  );
}

void main() {
  testWidgets(
    'startRadio on currently playing track keeps playback uninterrupted',
    (tester) async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await controller.playTracks(controller.libraryTracks, startIndex: 0);
      final playing = controller.currentTrack!;
      await controller.seek(const Duration(seconds: 42));
      expect(controller.playback.position, const Duration(seconds: 42));

      await controller.startRadio(seed: playing);
      expect(controller.currentTrack?.id, playing.id);
      expect(controller.playback.position, const Duration(seconds: 42));
      expect(controller.queue.tracks.length, greaterThan(1));
    },
  );

  testWidgets(
    'NowPlayingView shows Go to Album / Go to Artist in more sheet and Queue posters + controls',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);
      await controller.playTracks(controller.libraryTracks, startIndex: 0);

      String? openedAlbum;
      await tester.pumpWidget(
        _wrap(
          NowPlayingView(
            controller: controller,
            onOpenAlbum: (album, _) => openedAlbum = album,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // Open overflow sheet from Now Playing header.
      final moreBtn = find.byKey(const Key('now_playing_more_button'));
      expect(moreBtn, findsOneWidget);
      await tester.tap(moreBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('track_action_go_album')), findsOneWidget);
      expect(find.byKey(const Key('track_action_go_artist')), findsOneWidget);

      await tester.tap(find.byKey(const Key('track_action_go_album')));
      await tester.pumpAndSettle();
      expect(openedAlbum, controller.currentTrack!.album);

      // Switch to Queue tab and verify posters + shuffle/clear/more controls.
      await tester.tap(find.text('Queue'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('queue_poster_0')), findsOneWidget);
      expect(find.byKey(const Key('queue_shuffle_upcoming_btn')), findsOneWidget);
      expect(find.byKey(const Key('queue_clear_upcoming_btn')), findsOneWidget);
      expect(find.byKey(const Key('queue_item_more_0')), findsOneWidget);
    },
  );

  testWidgets(
    'Long-pressing a track in LibraryView opens TrackActionSheet',
    (tester) async {
      tester.view.physicalSize = const Size(420, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          LibraryView(
            controller: controller,
            onOpenAlbum: (_, _) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final firstTrackTitle = MetadataCleaner.clean(
        controller.libraryTracks.first.title,
      );
      await tester.longPress(find.text(firstTrackTitle).first);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('track_action_play_next')), findsOneWidget);
      expect(find.byKey(const Key('track_action_add_queue')), findsOneWidget);
      expect(find.byKey(const Key('track_action_go_artist')), findsOneWidget);
    },
  );

  testWidgets(
    'AdaptiveShell floats MiniPlayer without FHeader box, PluginsView scrolls full page, NowPlayingView adapts to landscape',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);
      await controller.playTracks(controller.libraryTracks, startIndex: 0);

      await tester.pumpWidget(
        _wrap(
          FScaffold(
            childPad: false,
            child: MusicPlayerApp(controller: controller),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // Floating mini player overlay sits in Stack over page, custom painted header (no FHeader).
      expect(
        find.byKey(const Key('floating_mini_player_overlay')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('immersive_shell_header')), findsOneWidget);
      expect(find.byType(FHeader), findsNothing);

      // PluginsView uses full-page scrolling list on compact.
      await tester.pumpWidget(_wrap(PluginsView(controller: controller)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('plugins_full_page_list')), findsOneWidget);

      // NowPlayingView adapts cleanly to landscape phone (760x360).
      tester.view.physicalSize = const Size(760, 360);
      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('now_playing_tabs')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LibraryView deduplicates A.R.Rahman vs A.R. Rahman, uses full-page scroll, and SearchView shows entity filters + online loader',
    (tester) async {
      tester.view.physicalSize = const Size(420, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // 1. Canonical artist deduplication
      expect(
        MultiArtistParser.canonicalKey('A.R.Rahman'),
        MultiArtistParser.canonicalKey('A.R. Rahman'),
      );
      expect(MultiArtistParser.normalizeDisplay('A.R.Rahman'), 'A.R. Rahman');

      final completer = Completer<List<Track>>();
      final controller = PlayerController(
        libraryTracks: [
          Track(
            id: 't1',
            title: 'Kun Faya Kun',
            artist: 'A.R.Rahman',
            album: 'Rockstar',
            duration: const Duration(minutes: 7, seconds: 50),
            uri: Uri.parse('file:///t1.flac'),
            format: 'flac',
            sampleRate: 96000,
          ),
          Track(
            id: 't2',
            title: 'Nadaan Parinde',
            artist: 'A.R. Rahman',
            album: 'Rockstar',
            duration: const Duration(minutes: 6, seconds: 26),
            uri: Uri.parse('file:///t2.mp3'),
            format: 'mp3',
            bitrate: 320,
          ),
        ],
        onSearchPlugins: (_) => completer.future,
      );
      addTearDown(controller.dispose);

      // 2. LibraryView full-page scroll + compact inline quality + deduplicated artists
      await tester.pumpWidget(
        _wrap(LibraryView(controller: controller, onOpenAlbum: (_, _) {})),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CustomScrollView), findsOneWidget);
      expect(find.textContaining('FLAC 96kHz'), findsOneWidget);

      await tester.tap(find.text('Artists'));
      await tester.pumpAndSettle();
      expect(find.text('A.R. Rahman'), findsOneWidget);
      expect(find.text('A.R.Rahman'), findsNothing);

      // 3. SearchView entity filters & online loader
      await tester.pumpWidget(_wrap(SearchView(controller: controller)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search_entity_albums')), findsOneWidget);
      expect(find.byKey(const Key('search_entity_artists')), findsOneWidget);
      expect(find.byKey(const Key('search_entity_songs')), findsOneWidget);

      await tester.tap(find.byKey(const Key('search_entity_albums')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search_album_Rockstar')), findsOneWidget);

      await tester.enterText(find.byType(FTextField), 'rock');
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('online_search_loader')), findsOneWidget);

      completer.complete(const []);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('online_search_loader')), findsNothing);
    },
  );

  testWidgets(
    'NowPlayingView artwork PageView previews and switches to next track on swipe',
    (tester) async {
      tester.view.physicalSize = const Size(420, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);
      await controller.playTracks(controller.libraryTracks, startIndex: 0);
      final firstId = controller.currentTrack!.id;

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pump(const Duration(milliseconds: 200));

      final pageView = find.byKey(const Key('artwork_page_view'));
      expect(pageView, findsOneWidget);

      final headerCol = tester.widget<Column>(
        find.byKey(const Key('now_playing_track_header')),
      );
      expect(headerCol.crossAxisAlignment, CrossAxisAlignment.center);

      await tester.fling(pageView, const Offset(-320, 0), 1000);
      await tester.pumpAndSettle();

      expect(controller.currentTrack!.id, isNot(firstId));
      expect(
        controller.currentTrack!.id,
        controller.libraryTracks[1].id,
      );
    },
  );

  testWidgets(
    'LibraryView sorts by cleaned display title and shows subtle alphabet section headers',
    (tester) async {
      tester.view.physicalSize = const Size(420, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(
        libraryTracks: [
          Track(
            id: 'z1',
            title: '001 (HP) Zebra Song',
            artist: 'Artist A',
            duration: const Duration(minutes: 3),
            uri: Uri.parse('file:///z1.mp3'),
          ),
          Track(
            id: 'a1',
            title: 'Alpha Song',
            artist: 'Artist B',
            duration: const Duration(minutes: 3),
            uri: Uri.parse('file:///a1.mp3'),
          ),
        ],
      );
      addTearDown(controller.dispose);

      // Sorted by cleaned title: Alpha Song ('A') comes before 001 (HP) Zebra Song ('Z').
      expect(controller.sortedLibraryTracks.first.id, 'a1');
      expect(controller.sortedLibraryTracks.last.id, 'z1');

      await tester.pumpWidget(
        _wrap(LibraryView(controller: controller, onOpenAlbum: (_, _) {})),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('library_section_A')), findsOneWidget);
      expect(find.byKey(const Key('library_section_Z')), findsOneWidget);
      expect(find.byKey(const Key('alphabet_scrub_rail')), findsOneWidget);
    },
  );
}
