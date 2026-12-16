import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold;

import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/performance_monitor.dart';
import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/album_view.dart';
import 'package:app_ui/src/screens/home_view.dart';
import 'package:app_ui/src/screens/now_playing_view.dart';
import 'package:app_ui/src/screens/playlist_view.dart';
import 'package:app_ui/src/screens/settings_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/command_palette_dialog.dart';
import 'package:app_ui/src/widgets/lyrics_share_dialog.dart';
import 'package:app_ui/src/widgets/mini_player.dart';
import 'package:app_ui/src/widgets/up_next_queue_sheet.dart';
import 'package:app_ui/src/widgets/waveform_seekbar.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: true);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(
      data: theme,
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );
}

List<String> _messages(AppLogger logger) =>
    logger.history.map((record) => record.message).whereType<String>().toList();

void _expectLogged(AppLogger logger, String message) {
  expect(
    _messages(logger),
    contains(message),
    reason: 'expected "$message" among ${_messages(logger)}',
  );
}

/// Minimal in-memory playlist store so the playlist screen has content.
class _FakePlaylistRepository implements PlaylistRepository {
  final Map<String, Playlist> _playlists = {};

  @override
  Future<List<Playlist>> allPlaylists() async => _playlists.values.toList();

  @override
  Future<Playlist?> playlist(String id) async => _playlists[id];

  @override
  Future<Playlist> createPlaylist(String name) async {
    final now = DateTime.now();
    final created = Playlist(
      id: name,
      name: name,
      createdAt: now,
      updatedAt: now,
    );
    _playlists[name] = created;
    return created;
  }

  @override
  Future<bool> renamePlaylist(String id, String newName) async {
    final existing = _playlists[id];
    if (existing == null) return false;
    _playlists[newName] = existing.copyWith(name: newName);
    _playlists.remove(id);
    return true;
  }

  @override
  Future<bool> deletePlaylist(String id) async => _playlists.remove(id) != null;

  @override
  Future<bool> setTracks(String id, List<Track> tracks) async {
    final existing = _playlists[id];
    if (existing == null) return false;
    _playlists[id] = existing.copyWith(tracks: tracks);
    return true;
  }

  @override
  Future<int> addTracks(String id, List<Track> tracks) async {
    final existing = _playlists[id];
    if (existing == null) return 0;
    final known = {for (final track in existing.tracks) track.id};
    final added = tracks.where((track) => !known.contains(track.id)).toList();
    _playlists[id] = existing.copyWith(tracks: [...existing.tracks, ...added]);
    return added.length;
  }

  @override
  Future<bool> removeTrack(String id, String trackId) async {
    final existing = _playlists[id];
    if (existing == null) return false;
    _playlists[id] = existing.copyWith(
      tracks: existing.tracks.where((track) => track.id != trackId).toList(),
    );
    return true;
  }

  @override
  Future<bool> reorderTrack(String id, int oldIndex, int newIndex) async {
    final existing = _playlists[id];
    if (existing == null) return false;
    if (oldIndex < 0 ||
        oldIndex >= existing.tracks.length ||
        newIndex < 0 ||
        newIndex >= existing.tracks.length ||
        oldIndex == newIndex) {
      return false;
    }
    final tracks = List<Track>.from(existing.tracks);
    final moved = tracks.removeAt(oldIndex);
    tracks.insert(newIndex, moved);
    _playlists[id] = existing.copyWith(tracks: tracks);
    return true;
  }
}

void main() {
  group('remaining logging call sites', () {
    testWidgets('album view logs play, shuffle and track play', (tester) async {
      final logger = AppLogger();
      final controller = PlayerController(logger: logger);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          AlbumView(
            controller: controller,
            albumTitle: 'Neon',
            tracks: controller.libraryTracks.take(2).toList(),
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Play'));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'Album: play "Neon"');

      await tester.tap(find.text('Shuffle'));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'Album: shuffle "Neon"');

      await tester.tap(find.text('Night Drive'));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'Album: play track "Night Drive"');
    });

    testWidgets('home view logs opening an album', (tester) async {
      final logger = AppLogger();
      final tracks = [
        ...PlayerController.demoLibrary,
        for (var i = 0; i < 15; i++)
          Track(
            id: 'extra_$i',
            title: 'Extra $i',
            artist: 'Artist $i',
            album: 'Extra Album ${i % 3}',
            duration: const Duration(minutes: 3),
          ),
      ];
      final controller = PlayerController(
        logger: logger,
        libraryTracks: tracks,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          HomeView(
            controller: controller,
            onOpenAlbum: (title, tracks, [_]) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Albums'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -320));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Neon').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Neon').last);
      await tester.pumpAndSettle();

      _expectLogged(logger, 'Home: opened album "Neon"');
    });

    testWidgets('playlist view logs play and shuffle', (tester) async {
      final logger = AppLogger();
      final controller = PlayerController(
        logger: logger,
        playlistRepository: _FakePlaylistRepository(),
      );
      addTearDown(controller.dispose);
      final playlist = await controller.createPlaylist('Road Trip');
      await controller.addTracksToPlaylist(
        playlist.id,
        controller.libraryTracks.take(2).toList(),
      );

      await tester.pumpWidget(
        _wrap(PlaylistView(controller: controller, playlistId: playlist.id)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('playlist_play_button')));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'Playlist: play "Road Trip"');

      await tester.tap(find.byKey(const Key('playlist_shuffle_button')));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'Playlist: shuffle "Road Trip"');
    });

    testWidgets('command palette logs the command it ran', (tester) async {
      final logger = AppLogger();
      final controller = PlayerController(logger: logger);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => FButton(
              onPress: () =>
                  CommandPaletteDialog.show(context, controller: controller),
              child: const Text('open palette'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('open palette'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start AI Radio'));
      await tester.pumpAndSettle();

      _expectLogged(logger, 'Command palette: ran "Start AI Radio"');
    });

    testWidgets('command palette logs the track it played', (tester) async {
      final logger = AppLogger();
      final controller = PlayerController(logger: logger);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => FButton(
              onPress: () =>
                  CommandPaletteDialog.show(context, controller: controller),
              child: const Text('open palette'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('open palette'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(FTextField), 'Low Tide');
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FTile, 'Low Tide'));
      await tester.pumpAndSettle();

      _expectLogged(logger, 'Command palette: played track "Low Tide"');
    });

    testWidgets('mini player logs transport taps', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final logger = AppLogger();
      final controller = PlayerController(logger: logger);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          Align(
            alignment: Alignment.bottomCenter,
            child: MiniPlayer(controller: controller, onOpenNowPlaying: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('mini_player_play_pause')));
      await tester.pump();
      _expectLogged(logger, 'Mini player: play');

      await tester.tap(find.byKey(const Key('mini_player_play_pause')));
      await tester.pump();
      _expectLogged(logger, 'Mini player: pause');

      await tester.tap(find.byKey(const Key('mini_player_next')));
      await tester.pump();
      _expectLogged(logger, 'Mini player: next');

      await tester.tap(find.byKey(const Key('mini_player_info')));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'Mini player: opened Now Playing');
    });

    testWidgets('up next sheet logs queue actions', (tester) async {
      tester.view.physicalSize = const Size(420, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final logger = AppLogger();
      final controller = PlayerController(logger: logger);
      addTearDown(controller.dispose);
      await controller.playTracks(controller.libraryTracks, startIndex: 0);

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => FButton(
              onPress: () => showUpNextQueueSheet(
                context: context,
                controller: controller,
              ),
              child: const Text('open queue'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('open queue'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('queue_lock_button')));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'Queue: lock on');

      await tester.tap(find.byKey(const Key('queue_actions_menu_btn')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('queue_shuffle_upcoming_btn')));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'Queue: shuffled');
    });

    testWidgets('settings view logs EQ changes', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final logger = AppLogger();
      final controller = PlayerController(logger: logger);
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Bass Boost'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bass Boost'));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'EQ: preset "Bass Boost"');
    });

    testWidgets('now playing logs shuffle and repeat toggles', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final logger = AppLogger();
      final controller = PlayerController(logger: logger);
      addTearDown(controller.dispose);
      await controller.playTracks(controller.libraryTracks, startIndex: 0);

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('shuffle_button')));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'Now Playing: shuffle on');

      await tester.tap(find.byKey(const Key('repeat_button')));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'Now Playing: repeat all');
    });

    testWidgets('now playing logs scrub start and seek', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final logger = AppLogger();
      final controller = PlayerController(logger: logger);
      addTearDown(controller.dispose);
      await controller.playTracks(controller.libraryTracks, startIndex: 0);

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pumpAndSettle();

      final topLeft = tester.getTopLeft(find.byType(WaveformSeekbar));
      final size = tester.getSize(find.byType(WaveformSeekbar));
      final gesture = await tester.startGesture(topLeft + const Offset(20, 5));
      await gesture.moveTo(
        topLeft + Offset((size.width * 2 / 3).round().toDouble(), 5),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 500));

      _expectLogged(logger, 'Now Playing: scrub start');
      expect(
        _messages(logger).where((m) => m.startsWith('Now Playing: seek to')),
        isNotEmpty,
        reason: 'expected a seek log among ${_messages(logger)}',
      );
    });

    testWidgets('lyrics share dialog logs preview open and dismiss', (
      tester,
    ) async {
      final logger = AppLogger();
      final controller = PlayerController(logger: logger);
      addTearDown(controller.dispose);
      final track = controller.libraryTracks.first;

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => FButton(
              onPress: () => LyricsShareDialog.show(
                context,
                track: track,
                lines: const ['A line of lyrics'],
                accentColor: const Color(0xFF7C5CFF),
                logger: logger,
              ),
              child: const Text('open lyrics card'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('open lyrics card'));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'Lyrics: share card opened for "Night Drive"');

      await tester.tap(find.byKey(const Key('close_lyrics_share_dialog')));
      await tester.pumpAndSettle();
      _expectLogged(logger, 'Lyrics: share card dismissed for "Night Drive"');
    });

    test('performance monitor logs lite mode changes', () {
      final logger = AppLogger();
      final monitor = PerformanceMonitor(
        attachToScheduler: false,
        logger: logger,
      );
      addTearDown(monitor.dispose);

      monitor.setLiteMode(true);
      _expectLogged(logger, 'Performance: lite mode on');

      monitor.setLiteMode(false);
      _expectLogged(logger, 'Performance: lite mode off');
    });
  });
}
