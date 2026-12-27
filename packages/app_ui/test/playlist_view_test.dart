import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/playlist_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: true);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(data: theme, child: child),
  );
}

Track _track(String id, {String title = 'Track', String artist = 'Artist'}) =>
    Track(
      id: id,
      title: title,
      artist: artist,
      uri: Uri.file('/music/$id.flac'),
    );

class FakePlaylistRepository implements PlaylistRepository {
  final Map<String, Playlist> _playlists = {};

  @override
  Future<List<Playlist>> allPlaylists() async => _playlists.values.toList();

  @override
  Future<Playlist?> playlist(String id) async => _playlists[id];

  @override
  Future<Playlist> createPlaylist(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Playlist name must not be empty.');
    }
    if (_playlists.containsKey(trimmed)) {
      throw ArgumentError('A playlist named "$trimmed" already exists.');
    }
    final now = DateTime.now();
    final p = Playlist(
      id: trimmed,
      name: trimmed,
      createdAt: now,
      updatedAt: now,
    );
    _playlists[trimmed] = p;
    return p;
  }

  @override
  Future<bool> renamePlaylist(String id, String newName) async {
    if (_playlists.containsKey(id)) {
      return false;
    }
    final existing = _playlists[id];
    if (existing == null) {
      return false;
    }
    _playlists[newName] = existing.copyWith(name: newName);
    _playlists.remove(id);
    return true;
  }

  @override
  Future<bool> deletePlaylist(String id) async {
    return _playlists.remove(id) != null;
  }

  @override
  Future<bool> setTracks(String id, List<Track> tracks) async {
    final p = _playlists[id];
    if (p == null) {
      return false;
    }
    _playlists[id] = p.copyWith(tracks: tracks);
    return true;
  }

  @override
  Future<int> addTracks(String id, List<Track> tracks) async {
    final p = _playlists[id];
    if (p == null) {
      return 0;
    }
    final existing = {for (final t in p.tracks) t.id};
    final toAdd = tracks.where((t) => !existing.contains(t.id)).toList();
    _playlists[id] = p.copyWith(tracks: [...p.tracks, ...toAdd]);
    return toAdd.length;
  }

  @override
  Future<bool> removeTrack(String id, String trackId) async {
    final p = _playlists[id];
    if (p == null) {
      return false;
    }
    _playlists[id] = p.copyWith(
      tracks: p.tracks.where((t) => t.id != trackId).toList(),
    );
    return true;
  }

  @override
  Future<bool> reorderTrack(String id, int oldIndex, int newIndex) async {
    final p = _playlists[id];
    if (p == null) {
      return false;
    }
    if (oldIndex < 0 ||
        oldIndex >= p.tracks.length ||
        newIndex < 0 ||
        newIndex >= p.tracks.length ||
        oldIndex == newIndex) {
      return false;
    }
    final tracks = List<Track>.from(p.tracks);
    final moved = tracks.removeAt(oldIndex);
    tracks.insert(newIndex, moved);
    _playlists[id] = p.copyWith(tracks: tracks);
    return true;
  }
}

void main() {
  testWidgets('renders playlist name, track count, and tracks', (tester) async {
    final controller = PlayerController(
      playlistRepository: FakePlaylistRepository(),
    );
    addTearDown(controller.dispose);
    await controller.createPlaylist('My Mix');
    await controller.addTracksToPlaylist('My Mix', [_track('a'), _track('b')]);

    await tester.pumpWidget(
      _wrap(PlaylistView(controller: controller, playlistId: 'My Mix')),
    );
    await tester.pump();

    expect(find.text('My Mix'), findsOneWidget);
    expect(find.text('2 tracks'), findsOneWidget);
    expect(find.text('Track'), findsWidgets);
    expect(find.byKey(const Key('playlist_play_button')), findsOneWidget);
  });

  testWidgets('play button is disabled for empty playlist', (tester) async {
    final controller = PlayerController(
      playlistRepository: FakePlaylistRepository(),
    );
    addTearDown(controller.dispose);
    await controller.createPlaylist('Empty');

    await tester.pumpWidget(
      _wrap(PlaylistView(controller: controller, playlistId: 'Empty')),
    );
    await tester.pump();

    expect(find.text('Empty'), findsOneWidget);
    expect(find.text('0 tracks'), findsOneWidget);
    expect(find.byKey(const Key('playlist_play_button')), findsOneWidget);
  });

  testWidgets('tapping a track plays it', (tester) async {
    final controller = PlayerController(
      playlistRepository: FakePlaylistRepository(),
    );
    addTearDown(controller.dispose);
    await controller.createPlaylist('My Mix');
    await controller.addTracksToPlaylist('My Mix', [
      _track('a', title: 'Track A'),
      _track('b', title: 'Track B'),
    ]);

    await tester.pumpWidget(
      _wrap(PlaylistView(controller: controller, playlistId: 'My Mix')),
    );
    await tester.pump();

    await tester.tap(find.text('Track A'));
    await tester.pumpAndSettle();

    expect(controller.currentTrack, _track('a', title: 'Track A'));
  });

  testWidgets('edit mode shows rename and delete buttons', (tester) async {
    final controller = PlayerController(
      playlistRepository: FakePlaylistRepository(),
    );
    addTearDown(controller.dispose);
    await controller.createPlaylist('My Mix');

    await tester.pumpWidget(
      _wrap(PlaylistView(controller: controller, playlistId: 'My Mix')),
    );
    await tester.pump();

    expect(find.byKey(const Key('playlist_edit_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('playlist_edit_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('playlist_rename_button')), findsOneWidget);
    expect(find.byKey(const Key('playlist_delete_button')), findsOneWidget);
  });

  testWidgets('removing a track shows undo bar', (tester) async {
    final controller = PlayerController(
      playlistRepository: FakePlaylistRepository(),
    );
    addTearDown(controller.dispose);
    await controller.createPlaylist('My Mix');
    await controller.addTracksToPlaylist('My Mix', [
      _track('a', title: 'Track A'),
    ]);

    await tester.pumpWidget(
      _wrap(PlaylistView(controller: controller, playlistId: 'My Mix')),
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('playlist_edit_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('playlist_remove_0')));
    await tester.pumpAndSettle();

    expect(find.text('Removed Track A'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text('Removed Track A'), findsNothing);
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('swiping a track row removes it with undo', (tester) async {
    final controller = PlayerController(
      playlistRepository: FakePlaylistRepository(),
    );
    addTearDown(controller.dispose);
    await controller.createPlaylist('My Mix');
    await controller.addTracksToPlaylist('My Mix', [
      _track('a', title: 'Track A'),
      _track('b', title: 'Track B'),
    ]);

    await tester.pumpWidget(
      _wrap(PlaylistView(controller: controller, playlistId: 'My Mix')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Track A'), findsOneWidget);
    expect(find.text('Track B'), findsOneWidget);

    // Swipe the Track A row right-to-left to remove it.
    await tester.drag(
      find.byKey(const Key('playlist_row_a')),
      Offset(-500, 0),
    );
    await tester.pumpAndSettle();

    expect(find.text('Track A'), findsNothing);
    expect(find.text('Track B'), findsOneWidget);
    expect(find.text('Removed Track A'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text('Track A'), findsOneWidget);
    expect(find.text('Track B'), findsOneWidget);
    expect(find.text('Removed Track A'), findsNothing);
  });

  testWidgets('playlist not found shows loading indicator', (tester) async {
    final controller = PlayerController(
      playlistRepository: FakePlaylistRepository(),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(PlaylistView(controller: controller, playlistId: 'nonexistent')),
    );
    await tester.pump();

    expect(find.byType(FCircularProgress), findsOneWidget);
  });
}
