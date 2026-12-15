import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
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
    'LibraryView Artists tab opens ArtistView stage with AI radio and albums',
    (tester) async {
      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const tracks = [
        Track(
          id: 'a1',
          title: 'Solaris',
          artist: 'Aurora',
          album: 'Horizon',
          duration: Duration(minutes: 4),
        ),
        Track(
          id: 'a2',
          title: 'Moonlight',
          artist: 'Aurora',
          album: 'Nocturne',
          duration: Duration(minutes: 3, seconds: 30),
        ),
      ];
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(LibraryView(controller: controller)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Artists'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_artist_Aurora')));
      await tester.pumpAndSettle();

      expect(find.byType(ArtistView), findsOneWidget);
      expect(find.byKey(const Key('artist_this_is_radio_btn')), findsOneWidget);
      expect(find.text('ALBUMS & EPS'), findsOneWidget);
      expect(find.text('Horizon'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets(
    'NowPlayingView shows Plays In queue badge and Crossfade peek pill',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const tracks = [
        Track(
          id: 'c1',
          title: 'Opening Track',
          artist: 'Aurora',
          duration: Duration(minutes: 4),
        ),
        Track(
          id: 'c2',
          title: 'Next Up Horizon',
          artist: 'Kite Theory',
          duration: Duration(minutes: 5),
        ),
      ];
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
      );
      addTearDown(controller.dispose);
      await controller.playTracks(tracks, startIndex: 0);
      if (!controller.isPlaying) {
        await controller.togglePlay();
      }
      await controller.setCrossfade(const Duration(seconds: 6));
      await controller.seek(const Duration(minutes: 3, seconds: 57));

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Crossfade peek appears when remaining <= crossfade (3s <= 6s) and playing
      expect(find.byKey(const Key('crossfade_peek_pill')), findsOneWidget);
      expect(find.text('Fading into: Next Up Horizon'), findsOneWidget);

      // Queue tab shows Plays In timing badge
      await tester.tap(find.text('Queue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('queue_plays_in_1')), findsOneWidget);
    },
  );

  testWidgets(
    'PlayerController caps pinned items at 4 and AdaptiveShell renders PINNED sidebar group',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);
      controller.togglePinnedItem('Mix 1');
      controller.togglePinnedItem('Mix 2');
      controller.togglePinnedItem('Mix 3');
      controller.togglePinnedItem('Mix 4');
      controller.togglePinnedItem('Late Night Focus');
      expect(controller.pinnedItems, [
        'Mix 2',
        'Mix 3',
        'Mix 4',
        'Late Night Focus',
      ]);

      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('sidebar_pinned_header')), findsOneWidget);
      expect(
        find.byKey(const Key('sidebar_pinned_Late Night Focus')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'LyricsView empty state offers Fetch Lyrics Online and LibraryView offers Fetch Missing Lyrics',
    (tester) async {
      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var fetchOnlineTapped = false;
      var backfillTapped = false;

      await tester.pumpWidget(
        _wrap(
          LyricsView(
            lyrics: null,
            position: Duration.zero,
            onFetchOnline: () => fetchOnlineTapped = true,
            onSearchOnline: (_, _) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('fetch_lyrics_online_btn')), findsOneWidget);
      expect(find.byKey(const Key('search_lyrics_online_btn')), findsOneWidget);
      await tester.tap(find.byKey(const Key('fetch_lyrics_online_btn')));
      await tester.pumpAndSettle();
      expect(fetchOnlineTapped, isTrue);

      final controller = PlayerController(
        onFetchMissingLyrics: (tracks, onProgress) async {
          backfillTapped = true;
          onProgress(tracks.length, tracks.length, 1);
          return (total: tracks.length, found: 1);
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(LibraryView(controller: controller)));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('library_fetch_missing_lyrics_btn')),
      );
      await tester.pumpAndSettle();
      expect(backfillTapped, isTrue);
    },
  );

  testWidgets(
    'Manual lyrics search dialog strips website/bracket junk and disposes cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? searchedTitle;
      PlayerThemePreset? savedPreset;
      final controller = PlayerController(
        onSaveUiPrefs: (preset, _) async => savedPreset = preset,
      );
      addTearDown(controller.dispose);
      controller.setThemePreset(PlayerThemePreset.walkmanRetro);
      expect(savedPreset, PlayerThemePreset.walkmanRetro);

      await tester.pumpWidget(
        _wrap(
          LyricsView(
            lyrics: null,
            position: Duration.zero,
            initialTitle: '01_Starlight_(PagalWorld.com)_[320kbps].mp3',
            initialArtist: 'Aurora (www.songspk.info)',
            onSearchOnline: (title, artist) async {
              searchedTitle = title;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('search_lyrics_online_btn')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('submit_manual_lyrics_search_btn')),
      );
      await tester.pumpAndSettle();
      expect(searchedTitle, 'Starlight');
    },
  );

  testWidgets(
    'NowPlaying redirects to ArtistView, LibraryView filters by artist, and theme defaults to Metrolist',
    (tester) async {
      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const tracks = [
        Track(
          id: 'x1',
          title: '01_Starlight_(PagalWorld.com).mp3',
          artist: 'Aurora (www.SongsPK.info)',
          duration: Duration(minutes: 4),
        ),
        Track(
          id: 'x2',
          title: 'Other Track',
          artist: 'Kite Theory',
          duration: Duration(minutes: 3),
        ),
      ];
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
      );
      addTearDown(controller.dispose);
      expect(controller.themePreset, PlayerThemePreset.metrolist);

      await controller.playTracks(tracks, startIndex: 0);

      await tester.pumpWidget(_wrap(LibraryView(controller: controller)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('artist_filter_bar')), findsOneWidget);
      expect(find.text('Other Track'), findsOneWidget);
      await tester.tap(find.byKey(const Key('artist_filter_Aurora')));
      await tester.pumpAndSettle();
      expect(find.text('Other Track'), findsNothing);
      expect(find.text('Starlight'), findsOneWidget);

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pumpAndSettle();
      expect(find.text('Starlight'), findsOneWidget);
      await tester.tap(find.byKey(const Key('now_playing_artist_tap')));
      await tester.pumpAndSettle();
      expect(find.byType(ArtistView), findsOneWidget);
    },
  );
}
