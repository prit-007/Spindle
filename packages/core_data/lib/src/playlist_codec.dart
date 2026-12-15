import 'package:core_domain/core_domain.dart';
import 'package:path/path.dart' as p;

/// Bidirectional `.m3u8` and `.xspf` playlist serializer/parser with relative
/// path portability.
final class PlaylistCodec {
  const PlaylistCodec._();

  static String toM3u8(Playlist playlist, {String? baseDir}) {
    final buf = StringBuffer('#EXTM3U\n#PLAYLIST:${playlist.name}\n');
    for (final track in playlist.tracks) {
      final secs = track.duration.inSeconds;
      buf.writeln('#EXTINF:$secs,${track.artist} - ${track.title}');
      final uri = track.uri;
      if (uri == null) {
        buf.writeln(track.id);
      } else if (uri.scheme == 'file' && baseDir != null) {
        buf.writeln(p.relative(uri.toFilePath(), from: baseDir));
      } else {
        buf.writeln(uri.toString());
      }
    }
    return buf.toString();
  }

  static List<Track> parseM3u8(String content, {String? baseDir}) {
    final tracks = <Track>[];
    final lines = content.split(RegExp(r'\r?\n'));
    String? pendingTitle;
    String? pendingArtist;
    Duration pendingDuration = Duration.zero;

    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('#EXTINF:')) {
        final rest = line.substring(8);
        final comma = rest.indexOf(',');
        if (comma >= 0) {
          final secs = int.tryParse(rest.substring(0, comma).trim()) ?? 0;
          pendingDuration = secs > 0 ? Duration(seconds: secs) : Duration.zero;
          final label = rest.substring(comma + 1).trim();
          final dash = label.indexOf(' - ');
          if (dash > 0) {
            pendingArtist = label.substring(0, dash).trim();
            pendingTitle = label.substring(dash + 3).trim();
          } else {
            pendingTitle = label;
          }
        }
        continue;
      }
      if (line.startsWith('#')) continue;

      final Uri resolvedUri;
      if (line.startsWith('http://') ||
          line.startsWith('https://') ||
          line.startsWith('file://')) {
        resolvedUri = Uri.parse(line);
      } else if (baseDir != null) {
        resolvedUri = Uri.file(p.normalize(p.join(baseDir, line)));
      } else {
        resolvedUri = Uri.file(line);
      }

      final fallbackName = p.basenameWithoutExtension(resolvedUri.path);
      tracks.add(
        Track(
          id: resolvedUri.toString(),
          title: pendingTitle ?? (fallbackName.isEmpty ? line : fallbackName),
          artist: pendingArtist ?? 'Unknown Artist',
          duration: pendingDuration,
          uri: resolvedUri,
        ),
      );
      pendingTitle = null;
      pendingArtist = null;
      pendingDuration = Duration.zero;
    }
    return tracks;
  }

  static String toXspf(Playlist playlist, {String? baseDir}) {
    String esc(String input) => input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;');

    final buf = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<playlist version="1" xmlns="http://xspf.org/ns/0/">')
      ..writeln('  <title>${esc(playlist.name)}</title>')
      ..writeln('  <trackList>');

    for (final track in playlist.tracks) {
      final loc = track.uri == null
          ? track.id
          : (track.uri!.scheme == 'file' && baseDir != null
                ? p.relative(track.uri!.toFilePath(), from: baseDir)
                : track.uri.toString());
      buf
        ..writeln('    <track>')
        ..writeln('      <location>${esc(loc)}</location>')
        ..writeln('      <title>${esc(track.title)}</title>')
        ..writeln('      <creator>${esc(track.artist)}</creator>');
      if (track.album != null) {
        buf.writeln('      <album>${esc(track.album!)}</album>');
      }
      if (track.duration > Duration.zero) {
        buf.writeln(
          '      <duration>${track.duration.inMilliseconds}</duration>',
        );
      }
      buf.writeln('    </track>');
    }
    buf
      ..writeln('  </trackList>')
      ..writeln('</playlist>');
    return buf.toString();
  }

  static List<Track> parseXspf(String xml, {String? baseDir}) {
    String unesc(String input) => input
        .replaceAll('&quot;', '"')
        .replaceAll('&gt;', '>')
        .replaceAll('&lt;', '<')
        .replaceAll('&amp;', '&');

    String? tagValue(String block, String tag) {
      final m = RegExp('<$tag>(.*?)</$tag>', dotAll: true).firstMatch(block);
      return m == null ? null : unesc(m.group(1)!.trim());
    }

    final tracks = <Track>[];
    final trackBlocks = RegExp(
      r'<track>(.*?)</track>',
      dotAll: true,
    ).allMatches(xml);
    for (final m in trackBlocks) {
      final block = m.group(1)!;
      final loc = tagValue(block, 'location') ?? '';
      if (loc.isEmpty) continue;
      final Uri uri;
      if (loc.startsWith('http://') ||
          loc.startsWith('https://') ||
          loc.startsWith('file://')) {
        uri = Uri.parse(loc);
      } else if (baseDir != null) {
        uri = Uri.file(p.normalize(p.join(baseDir, loc)));
      } else {
        uri = Uri.file(loc);
      }
      final durMs = int.tryParse(tagValue(block, 'duration') ?? '') ?? 0;
      tracks.add(
        Track(
          id: uri.toString(),
          title:
              tagValue(block, 'title') ?? p.basenameWithoutExtension(uri.path),
          artist: tagValue(block, 'creator') ?? 'Unknown Artist',
          album: tagValue(block, 'album'),
          duration: durMs > 0 ? Duration(milliseconds: durMs) : Duration.zero,
          uri: uri,
        ),
      );
    }
    return tracks;
  }
}
