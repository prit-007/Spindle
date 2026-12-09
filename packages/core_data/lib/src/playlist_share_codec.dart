import 'dart:convert';
import 'dart:io';

import 'package:core_domain/core_domain.dart';

/// Encodes and decodes cross-source playlists (metadata + ISRCs) into a compact
/// Zlib-compressed `mplay://playlist/` URI payload for QR codes or local drop.
final class PlaylistShareCodec {
  const PlaylistShareCodec._();

  static const String _prefix = 'mplay://playlist/';

  /// Encodes [playlist] and [tracks] into a compact shareable URI string.
  static String encode({
    required Playlist playlist,
    required List<Track> tracks,
  }) {
    final payload = jsonEncode({
      'n': playlist.name,
      't': [
        for (final track in tracks)
          {
            't': track.title,
            'a': track.artist,
            if (track.album != null) 'al': track.album,
            if (track.duration > Duration.zero) 'd': track.duration.inSeconds,
            if (track.isrc != null) 'i': track.isrc,
          },
      ],
    });
    final compressed = ZLibCodec(level: 9).encode(utf8.encode(payload));
    return '$_prefix${base64UrlEncode(compressed)}';
  }

  /// Decodes a `mplay://playlist/...` share URI back into a playlist name and track signatures.
  static ({String name, List<Track> tracks}) decode(String encoded) {
    if (!encoded.startsWith(_prefix)) {
      throw const FormatException('Invalid playlist share URI prefix');
    }
    final rawB64 = encoded.substring(_prefix.length).trim();
    final compressed = base64Url.decode(rawB64);
    final jsonStr = utf8.decode(ZLibCodec().decode(compressed));
    final map = jsonDecode(jsonStr) as Map<String, dynamic>;
    final name = map['n']?.toString() ?? 'Shared Playlist';
    final rawTracks = (map['t'] as List<dynamic>?) ?? const [];
    final tracks = <Track>[
      for (var i = 0; i < rawTracks.length; i++)
        if (rawTracks[i] is Map<String, dynamic>)
          _decodeTrack(i, rawTracks[i] as Map<String, dynamic>),
    ];
    return (name: name, tracks: tracks);
  }

  static Track _decodeTrack(int index, Map<String, dynamic> map) {
    final secs = (map['d'] as num?)?.toInt() ?? 0;
    return Track(
      id: 'shared:$index',
      sourceId: 'shared',
      title: map['t']?.toString() ?? 'Unknown Title',
      artist: map['a']?.toString() ?? 'Unknown Artist',
      album: map['al']?.toString(),
      duration: Duration(seconds: secs),
      isrc: map['i']?.toString(),
    );
  }
}
