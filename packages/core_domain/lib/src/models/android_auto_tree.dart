import 'package:core_domain/src/models/playlist.dart';
import 'package:core_domain/src/models/smart_playlist.dart';
import 'package:core_domain/src/models/track.dart';

/// A single node in the Android Auto media browse hierarchy (max depth 3).
final class BrowseNode {
  const BrowseNode({
    required this.id,
    required this.title,
    this.subtitle,
    this.isBrowsable = false,
    this.isPlayable = false,
    this.children = const [],
  });

  final String id;
  final String title;
  final String? subtitle;
  final bool isBrowsable;
  final bool isPlayable;
  final List<BrowseNode> children;

  int get maxDepth {
    if (children.isEmpty) return 1;
    var deepest = 0;
    for (final child in children) {
      final d = child.maxDepth;
      if (d > deepest) deepest = d;
    }
    return 1 + deepest;
  }
}

/// Pure-Dart Android Auto browse tree builder (depth <= 3):
/// Root -> Category (Recent, Albums, Artists, Playlists, Smart playlists, Radio stations) -> Items.
final class AndroidAutoBrowseTree {
  static BrowseNode build({
    required List<Track> recentTracks,
    required List<Track> libraryTracks,
    required List<Playlist> playlists,
    required List<SmartPlaylist> smartPlaylists,
    required List<Track> radioStations,
  }) {
    final albums = <String>{
      for (final t in libraryTracks)
        if ((t.album ?? '').trim().isNotEmpty) t.album!.trim(),
    }.toList()
      ..sort();
    final artists = <String>{
      for (final t in libraryTracks)
        if (t.artist.trim().isNotEmpty) t.artist.trim(),
    }.toList()
      ..sort();

    return BrowseNode(
      id: 'root',
      title: 'Music Player',
      isBrowsable: true,
      children: [
        BrowseNode(
          id: 'cat:recent',
          title: 'Recent',
          isBrowsable: true,
          children: [
            for (final t in recentTracks.take(25))
              BrowseNode(
                id: 'track:${t.id}',
                title: t.title,
                subtitle: t.artist,
                isPlayable: true,
              ),
          ],
        ),
        BrowseNode(
          id: 'cat:albums',
          title: 'Albums',
          isBrowsable: true,
          children: [
            for (final album in albums.take(50))
              BrowseNode(
                id: 'album:$album',
                title: album,
                isPlayable: true,
              ),
          ],
        ),
        BrowseNode(
          id: 'cat:artists',
          title: 'Artists',
          isBrowsable: true,
          children: [
            for (final artist in artists.take(50))
              BrowseNode(
                id: 'artist:$artist',
                title: artist,
                isPlayable: true,
              ),
          ],
        ),
        BrowseNode(
          id: 'cat:playlists',
          title: 'Playlists',
          isBrowsable: true,
          children: [
            for (final pl in playlists)
              BrowseNode(
                id: 'playlist:${pl.id}',
                title: pl.name,
                subtitle: '${pl.tracks.length} tracks',
                isPlayable: true,
              ),
          ],
        ),
        BrowseNode(
          id: 'cat:smart_playlists',
          title: 'Smart playlists',
          isBrowsable: true,
          children: [
            for (final sp in smartPlaylists)
              BrowseNode(
                id: 'smart:${sp.id}',
                title: sp.name,
                isPlayable: true,
              ),
          ],
        ),
        BrowseNode(
          id: 'cat:radio',
          title: 'Radio stations',
          isBrowsable: true,
          children: [
            for (final st in radioStations)
              BrowseNode(
                id: 'radio:${st.id}',
                title: st.title,
                subtitle: st.artist,
                isPlayable: true,
              ),
          ],
        ),
      ],
    );
  }
}
