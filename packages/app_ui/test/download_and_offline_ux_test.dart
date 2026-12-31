import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/album_view.dart';
import 'package:app_ui/src/screens/artist_view.dart';
import 'package:app_ui/src/screens/cache_management_view.dart';
import 'package:app_ui/src/screens/home_view.dart';
import 'package:app_ui/src/screens/library_view.dart';
import 'package:app_ui/src/screens/now_playing_view.dart';
import 'package:app_ui/src/screens/playlist_view.dart';
import 'package:app_ui/src/screens/plugins_view.dart';
import 'package:app_ui/src/screens/radio_screen.dart';
import 'package:app_ui/src/screens/search_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/item_context_menu.dart';
import 'package:app_ui/src/widgets/track_action_sheet.dart';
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
    home: FScaffold(childPad: false, child: child),
  );
}

class _FakePlaylistRepo implements PlaylistRepository {
  final Map<String, Playlist> _items = {};

  @override
  Future<List<Playlist>> allPlaylists() async => _items.values.toList();

  @override
  Future<Playlist?> playlist(String id) async => _items[id];

  @override
  Future<Playlist> createPlaylist(String name) async {
    final now = DateTime.now();
    final p = Playlist(id: name, name: name, createdAt: now, updatedAt: now);
    _items[name] = p;
    return p;
  }

  @override
  Future<int> addTracks(String id, List<Track> tracks) async {
    final existing = _items[id];
    if (existing == null) return 0;
    _items[id] = existing.copyWith(tracks: [...existing.tracks, ...tracks]);
    return tracks.length;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _remoteTrack = Track(
  id: 'yt_1',
  sourceId: 'yt_music',
  title: 'Starlight Stream',
  artist: 'Nova',
  album: 'Orbit',
  duration: const Duration(minutes: 3, seconds: 20),
  uri: Uri.parse('https://example.com/starlight.m4a'),
  bitrate: 256,
  format: 'OPUS',
);

final _localTrack = Track(
  id: 'loc_1',
  sourceId: 'local',
  title: 'Local Vinyl',
  artist: 'Crate',
  album: 'Pressings',
  duration: const Duration(minutes: 4, seconds: 10),
  uri: Uri.file('/music/local_vinyl.flac'),
  bitrate: 1411,
  format: 'FLAC',
);

void main() {
  testWidgets(
    'PlayerController.downloadTrack tracks progress, marks downloaded, and adds local track',
    (tester) async {
      final controller = PlayerController(
        libraryTracks: [_localTrack],
        onDownloadTrack: (track, onProgress) async {
          onProgress(0.5);
          await Future<void>.delayed(const Duration(milliseconds: 10));
          onProgress(1.0);
          return track.copyWith(
            sourceId: 'local',
            uri: Uri.file('/downloads/${track.id}.m4a'),
          );
        },
      );
      addTearDown(controller.dispose);

      expect(controller.isTrackDownloaded(_remoteTrack.id), isFalse);

      final future = controller.downloadTrack(_remoteTrack);
      await tester.pump(const Duration(milliseconds: 20));
      final result = await future;
      expect(result, isNotNull);
      expect(controller.isTrackDownloaded(_remoteTrack.id), isTrue);
      expect(controller.downloadProgressFor(_remoteTrack.id), isNull);
      expect(
        controller.libraryTracks.any(
          (t) => t.id == _remoteTrack.id && t.sourceId == 'local',
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'SearchView shows source badge and download button for remote tracks',
    (tester) async {
      var downloadedId = '';
      final controller = PlayerController(
        libraryTracks: [_localTrack],
        onSearchPlugins: (_) async => [_remoteTrack],
        onDownloadTrack: (track, onProgress) async {
          downloadedId = track.id;
          onProgress(1.0);
          return track.copyWith(
            sourceId: 'local',
            uri: Uri.file('/downloads/${track.id}.m4a'),
          );
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(SearchView(controller: controller)));
      await tester.pump();

      await tester.enterText(find.byType(EditableText), 'Starlight');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 450));

      expect(
        find.byKey(Key('search_source_badge_${_remoteTrack.id}')),
        findsOneWidget,
      );
      final dlBtn = find.byKey(Key('download_track_${_remoteTrack.id}'));
      expect(dlBtn, findsOneWidget);

      await tester.tap(dlBtn);
      await tester.pump(const Duration(milliseconds: 100));
      expect(downloadedId, _remoteTrack.id);
      expect(controller.isTrackDownloaded(_remoteTrack.id), isTrue);
    },
  );

  testWidgets('TrackActionSheet shows Save Offline action for remote tracks', (
    tester,
  ) async {
    var downloaded = false;
    final controller = PlayerController(
      libraryTracks: [_localTrack],
      onDownloadTrack: (track, onProgress) async {
        downloaded = true;
        return track.copyWith(
          sourceId: 'local',
          uri: Uri.file('/downloads/${track.id}.m4a'),
        );
      },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => FButton(
            key: const Key('open_sheet_btn'),
            onPress: () => showTrackActionSheet(
              context,
              controller: controller,
              track: _remoteTrack,
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open_sheet_btn')));
    await tester.pump(const Duration(milliseconds: 300));

    final actionBtn = find.byKey(const Key('action_download_track'));
    expect(actionBtn, findsOneWidget);
    await tester.ensureVisible(actionBtn);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(actionBtn);
    await tester.pump(const Duration(milliseconds: 100));
    expect(downloaded, isTrue);
  });

  testWidgets('LibraryView Offline Ready pill filters out remote-only tracks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 890);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController(
      libraryTracks: [_localTrack, _remoteTrack],
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(LibraryView(controller: controller)));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Local Vinyl'), findsOneWidget);
    expect(find.text('Starlight Stream'), findsOneWidget);

    final offlinePill = find.byKey(const Key('library_offline_filter_pill'));
    expect(offlinePill, findsOneWidget);

    await tester.tap(offlinePill);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Local Vinyl'), findsOneWidget);
    expect(find.text('Starlight Stream'), findsNothing);
  });

  testWidgets(
    'PluginsView shows Stream & Download capability badge for audioSource plugins',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final plugin = (
        manifest: PluginManifest(
          id: 'mornye.yt',
          name: 'Mornye YT',
          version: '1.0.0',
          capabilities: const {PluginCapability.audioSource},
          allowedDomains: const {'youtube.com'},
        ),
        enabled: true,
      );
      final controller = PlayerController(pluginsProvider: () => [plugin]);
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(PluginsView(controller: controller)));
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.byKey(const Key('plugin_download_badge_mornye.yt')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('plugins_downloads_summary')),
        findsOneWidget,
      );
    },
  );

  testWidgets('ItemContextMenu shows Save Offline for remote tracks', (
    tester,
  ) async {
    var downloaded = false;
    final controller = PlayerController(
      libraryTracks: [_localTrack],
      onDownloadTrack: (track, onProgress) async {
        downloaded = true;
        return track.copyWith(
          sourceId: 'local',
          uri: Uri.file('/downloads/${track.id}.m4a'),
        );
      },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => FButton(
            key: const Key('open_ctx_btn'),
            onPress: () => ItemContextMenu.show<void>(
              context: context,
              offset: const Offset(40, 40),
              controller: controller,
              track: _remoteTrack,
            ),
            child: const Text('Ctx'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open_ctx_btn')));
    await tester.pump(const Duration(milliseconds: 100));

    final dlItem = find.byKey(const Key('item_menu_download_track'));
    expect(dlItem, findsOneWidget);
    await tester.tap(dlItem);
    await tester.pump(const Duration(milliseconds: 100));
    expect(downloaded, isTrue);
  });

  testWidgets(
    'NowPlayingView shows download button for remote non-live tracks',
    (tester) async {
      tester.view.physicalSize = const Size(400, 890);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var downloaded = false;
      final controller = PlayerController(
        tracks: [_remoteTrack],
        libraryTracks: [_remoteTrack],
        onDownloadTrack: (track, onProgress) async {
          downloaded = true;
          return track.copyWith(
            sourceId: 'local',
            uri: Uri.file('/downloads/${track.id}.m4a'),
          );
        },
      );
      addTearDown(controller.dispose);
      await controller.playLibraryTrack(0);

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pump(const Duration(milliseconds: 150));

      final btn = find.byKey(const Key('np_download_track_btn'));
      expect(btn, findsOneWidget);
      await tester.tap(btn);
      await tester.pump(const Duration(milliseconds: 100));
      expect(downloaded, isTrue);
    },
  );

  testWidgets('HomeView header offline toggle flips controller.isOffline', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 890);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController(
      libraryTracks: [_localTrack, _remoteTrack],
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(HomeView(controller: controller, onOpenAlbum: (_, _, [_]) {})),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final toggle = find.byKey(const Key('home_offline_toggle'));
    expect(toggle, findsOneWidget);
    expect(controller.isOffline, isFalse);

    await tester.tap(toggle);
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.isOffline, isTrue);
  });

  testWidgets(
    'AlbumView shows Save Offline button for remote album tracks and downloads them',
    (tester) async {
      final downloadedIds = <String>[];
      final controller = PlayerController(
        libraryTracks: [_remoteTrack],
        playlistRepository: _FakePlaylistRepo(),
        onDownloadTrack: (track, onProgress) async {
          downloadedIds.add(track.id);
          return track.copyWith(
            sourceId: 'local',
            uri: Uri.file('/downloads/${track.id}.m4a'),
          );
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          AlbumView(
            controller: controller,
            albumTitle: 'Orbit',
            tracks: [_remoteTrack],
            onBack: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final btn = find.byKey(const Key('album_download_all_btn'));
      expect(btn, findsOneWidget);
      await tester.tap(btn);
      await tester.pump(const Duration(milliseconds: 100));
      expect(downloadedIds, contains(_remoteTrack.id));
    },
  );

  testWidgets('LibraryView remote track row shows quick download button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 890);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var downloaded = false;
    final controller = PlayerController(
      libraryTracks: [_remoteTrack],
      onDownloadTrack: (track, onProgress) async {
        downloaded = true;
        return track.copyWith(
          sourceId: 'local',
          uri: Uri.file('/downloads/${track.id}.m4a'),
        );
      },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(LibraryView(controller: controller)));
    await tester.pump(const Duration(milliseconds: 100));

    final dlBtn = find.byKey(Key('library_download_${_remoteTrack.id}'));
    expect(dlBtn, findsOneWidget);
    await tester.tap(dlBtn);
    await tester.pump(const Duration(milliseconds: 100));
    expect(downloaded, isTrue);
  });

  testWidgets('ArtistView shows Save Offline button for remote artist tracks', (
    tester,
  ) async {
    final downloadedIds = <String>[];
    final controller = PlayerController(
      libraryTracks: [_remoteTrack],
      playlistRepository: _FakePlaylistRepo(),
      onDownloadTrack: (track, onProgress) async {
        downloadedIds.add(track.id);
        return track.copyWith(
          sourceId: 'local',
          uri: Uri.file('/downloads/${track.id}.m4a'),
        );
      },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(
        ArtistView(
          controller: controller,
          artistName: 'Nova',
          tracks: [_remoteTrack],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final btn = find.byKey(const Key('artist_download_all_btn'));
    expect(btn, findsOneWidget);
    await tester.tap(btn);
    await tester.pump(const Duration(milliseconds: 100));
    expect(downloadedIds, contains(_remoteTrack.id));
  });

  testWidgets(
    'PlaylistView shows Save Offline button for remote playlist tracks',
    (tester) async {
      final downloadedIds = <String>[];
      final controller = PlayerController(
        libraryTracks: [_remoteTrack],
        playlistRepository: _FakePlaylistRepo(),
        onDownloadTrack: (track, onProgress) async {
          downloadedIds.add(track.id);
          return track.copyWith(
            sourceId: 'local',
            uri: Uri.file('/downloads/${track.id}.m4a'),
          );
        },
      );
      addTearDown(controller.dispose);
      final pl = await controller.createPlaylist('Roadtrip');
      await controller.addTracksToPlaylist(pl.id, [_remoteTrack]);

      await tester.pumpWidget(
        _wrap(PlaylistView(controller: controller, playlistId: pl.id)),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final btn = find.byKey(const Key('playlist_download_all_btn'));
      expect(btn, findsOneWidget);
      await tester.tap(btn);
      await tester.pump(const Duration(milliseconds: 100));
      expect(downloadedIds, contains(_remoteTrack.id));
    },
  );

  testWidgets(
    'HomeView Recently Added remote track row shows quick download button',
    (tester) async {
      tester.view.physicalSize = const Size(400, 890);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var downloaded = false;
      final controller = PlayerController(
        libraryTracks: [_remoteTrack],
        playlistRepository: _FakePlaylistRepo(),
        onDownloadTrack: (track, onProgress) async {
          downloaded = true;
          return track.copyWith(
            sourceId: 'local',
            uri: Uri.file('/downloads/${track.id}.m4a'),
          );
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(HomeView(controller: controller, onOpenAlbum: (_, _, [_]) {})),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final dlBtn = find.byKey(Key('home_download_${_remoteTrack.id}'));
      expect(dlBtn, findsOneWidget);
      await tester.ensureVisible(dlBtn);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(dlBtn);
      await tester.pump(const Duration(milliseconds: 100));
      expect(downloaded, isTrue);
    },
  );

  testWidgets(
    'maybeAutoFillQueue blends online plugin tracks when online and skips them when offline',
    (tester) async {
      final onlinePick = Track(
        id: 'yt_rec_1',
        sourceId: 'yt_music',
        title: 'Online Discovery',
        artist: 'Crate',
        duration: const Duration(minutes: 3),
        uri: Uri.parse('https://example.com/rec1.m4a'),
      );
      final controller = PlayerController(
        tracks: [_localTrack],
        libraryTracks: [_localTrack],
        onSearchPlugins: (_) async => [onlinePick],
      );
      addTearDown(controller.dispose);
      await controller.playLibraryTrack(0);

      await controller.maybeAutoFillQueue();
      expect(controller.queue.tracks.any((t) => t.id == onlinePick.id), isTrue);

      // Now switch to offline mode and reset queue to just local track.
      controller.setOffline(true);
      await controller.playLibraryTrack(0);
      await controller.maybeAutoFillQueue();
      expect(
        controller.queue.tracks.any((t) => t.id == onlinePick.id),
        isFalse,
      );
    },
  );

  testWidgets(
    'PlayerController.downloadTrack records failure reason and clears on retry',
    (tester) async {
      var shouldFail = true;
      final controller = PlayerController(
        libraryTracks: [_localTrack],
        onDownloadTrack: (track, onProgress) async {
          if (shouldFail) {
            throw Exception('Network timeout');
          }
          return track.copyWith(
            sourceId: 'local',
            uri: Uri.file('/downloads/${track.id}.m4a'),
          );
        },
      );
      addTearDown(controller.dispose);

      final failed = await controller.downloadTrack(_remoteTrack);
      expect(failed, isNull);
      expect(controller.downloadErrorFor(_remoteTrack.id), isNotNull);
      expect(controller.failedDownloadsCount, 1);

      shouldFail = false;
      final retried = await controller.downloadTrack(_remoteTrack);
      expect(retried, isNotNull);
      expect(controller.downloadErrorFor(_remoteTrack.id), isNull);
      expect(controller.failedDownloadsCount, 0);
    },
  );

  testWidgets('CacheManagementView renders Offline Downloads summary card', (
    tester,
  ) async {
    final controller = PlayerController(libraryTracks: [_localTrack]);
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(CacheManagementView(controller: controller)));
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.byKey(const Key('cache_offline_downloads_card')),
      findsOneWidget,
    );
    expect(find.textContaining('1 offline'), findsOneWidget);
  });

  testWidgets(
    'HomeView hides Suggested Online section when isOffline is true',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(
        libraryTracks: [_localTrack],
        onFetchSuggestedTracks: () async => [_remoteTrack],
      );
      addTearDown(controller.dispose);
      await tester.pump(const Duration(milliseconds: 50));

      await tester.pumpWidget(
        _wrap(HomeView(controller: controller, onOpenAlbum: (_, _, [_]) {})),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Suggested Online'), findsOneWidget);

      controller.setOffline(true);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Suggested Online'), findsNothing);
    },
  );

  testWidgets('RadioScreen ON AIR banner Save Track saves ICY match offline', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 890);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final radioTrack = Track(
      id: 'rad_1',
      sourceId: 'radio',
      title: 'Midnight FM',
      artist: 'Aurora - Night Drive',
      duration: Duration.zero,
      uri: Uri.parse('https://radio.example.com/stream'),
      isLiveStream: true,
    );
    var savedId = '';
    final controller = PlayerController(
      tracks: [radioTrack],
      libraryTracks: [radioTrack],
      onSearchPlugins: (_) async => [_remoteTrack],
      onDownloadTrack: (track, onProgress) async {
        savedId = track.id;
        return track.copyWith(
          sourceId: 'local',
          uri: Uri.file('/downloads/${track.id}.m4a'),
        );
      },
    );
    addTearDown(controller.dispose);
    await controller.playTrack(radioTrack);

    await tester.pumpWidget(_wrap(RadioScreen(controller: controller)));
    await tester.pump(const Duration(milliseconds: 100));

    final saveBtn = find.byKey(const Key('radio_save_icy_btn'));
    expect(saveBtn, findsOneWidget);
    await tester.tap(saveBtn);
    await tester.pump(const Duration(milliseconds: 100));
    expect(savedId, _remoteTrack.id);
  });

  testWidgets(
    'SearchView uses cohesive calm Search header across compact portrait and landscape',
    (tester) async {
      final controller = PlayerController(libraryTracks: [_localTrack]);
      addTearDown(controller.dispose);

      for (final size in const [Size(360, 800), Size(844, 390)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(_wrap(SearchView(controller: controller)));
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byKey(const Key('search_hero_banner')), findsOneWidget);
        expect(find.text('Search'), findsOneWidget);
        expect(find.text('DISCOVER & QUERY'), findsNothing);
        expect(tester.takeException(), isNull);
      }
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    },
  );

  testWidgets(
    'TrackActionSheet lists plugin qualities and downloads chosen quality',
    (tester) async {
      AudioQuality? downloadedQuality;
      final controller = PlayerController(
        onListTrackQualities: (track) async => [
          ResolvedStream(
            url: Uri.parse('https://dl.example.com/low.m4a'),
            quality: AudioQuality.low,
            codec: 'aac',
            bitrateKbps: 96,
          ),
          ResolvedStream(
            url: Uri.parse('https://dl.example.com/master.flac'),
            quality: AudioQuality.lossless,
            codec: 'flac',
            bitrateKbps: 1411,
            sampleRateHz: 96000,
          ),
        ],
        onDownloadTrackWithQuality: (track, quality, onProgress) async {
          downloadedQuality = quality;
          onProgress(1.0);
          return track.copyWith(
            sourceId: 'local',
            uri: Uri.parse('file:///downloads/${track.id}.flac'),
            format: 'flac',
          );
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => FButton(
              onPress: () => showTrackActionSheet(
                context,
                controller: controller,
                track: _remoteTrack,
              ),
              child: const Text('Open Menu'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Menu'));
      await tester.pumpAndSettle();

      final qualityBtn = find.byKey(const Key('action_download_quality'));
      expect(qualityBtn, findsOneWidget);
      await tester.tap(qualityBtn);
      await tester.pumpAndSettle();

      expect(find.text('LOSSLESS'), findsOneWidget);
      expect(find.text('FLAC • 1411 kbps • 96 kHz'), findsOneWidget);
      expect(find.text('AAC • 96 kbps'), findsOneWidget);

      await tester.tap(find.byKey(const Key('download_quality_lossless')));
      await tester.pumpAndSettle();

      expect(downloadedQuality, AudioQuality.lossless);
      expect(controller.isTrackDownloaded(_remoteTrack.id), isTrue);
    },
  );
}
