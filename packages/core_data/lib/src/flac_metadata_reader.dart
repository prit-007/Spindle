import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Extracted FLAC metadata tags, audio stream properties, and cover art URI.
final class FlacMetadata {
  const FlacMetadata({
    this.title,
    this.artist,
    this.album,
    this.genre,
    this.year,
    this.trackNumber,
    this.discNumber,
    this.sampleRate,
    this.durationMs = 0,
    this.artworkUri,
  });

  final String? title;
  final String? artist;
  final String? album;
  final String? genre;
  final int? year;
  final int? trackNumber;
  final int? discNumber;
  final int? sampleRate;
  final int durationMs;
  final String? artworkUri;
}

/// Pure-Dart FLAC metadata block parser (`STREAMINFO`, `VORBIS_COMMENT`,
/// `PICTURE`). Reads only the metadata header blocks via [RandomAccessFile]
/// so large lossless files are never buffered into memory.
final class FlacMetadataReader {
  const FlacMetadataReader._();

  static Future<FlacMetadata?> read(File file, {Directory? artCacheDir}) async {
    RandomAccessFile? raf;
    try {
      raf = await file.open(mode: FileMode.read);
      final magic = await raf.read(4);
      if (magic.length < 4 ||
          magic[0] != 0x66 || // f
          magic[1] != 0x4C || // L
          magic[2] != 0x61 || // a
          magic[3] != 0x43) {
        return null;
      }

      int? sampleRate;
      int durationMs = 0;
      String? title;
      String? artist;
      String? album;
      String? genre;
      int? year;
      int? trackNumber;
      int? discNumber;
      String? artworkUri;

      var isLast = false;
      while (!isLast) {
        final header = await raf.read(4);
        if (header.length < 4) break;
        isLast = (header[0] & 0x80) != 0;
        final blockType = header[0] & 0x7F;
        final length = (header[1] << 16) | (header[2] << 8) | header[3];
        if (length <= 0) break;

        if (blockType == 0 && length >= 18) {
          // STREAMINFO
          final data = await raf.read(length);
          if (data.length >= 18) {
            sampleRate =
                (data[10] << 12) | (data[11] << 4) | ((data[12] >> 4) & 0x0F);
            final totalSamples =
                ((data[13] & 0x0F) << 32) |
                (data[14] << 24) |
                (data[15] << 16) |
                (data[16] << 8) |
                data[17];
            if (sampleRate > 0 && totalSamples > 0) {
              durationMs = ((totalSamples * 1000) / sampleRate).round();
            }
          }
        } else if (blockType == 4 && length <= 4 * 1024 * 1024) {
          // VORBIS_COMMENT
          final data = await raf.read(length);
          final tags = _parseVorbisComments(data);
          title = _nonEmpty(tags['TITLE']);
          artist = _nonEmpty(tags['ARTIST']) ?? _nonEmpty(tags['ALBUMARTIST']);
          album = _nonEmpty(tags['ALBUM']);
          genre = _nonEmpty(tags['GENRE']);
          trackNumber = _parseLeadingInt(tags['TRACKNUMBER'] ?? tags['TRACK']);
          discNumber = _parseLeadingInt(tags['DISCNUMBER'] ?? tags['DISC']);
          year = _parseYear(tags['DATE'] ?? tags['YEAR']);
        } else if (blockType == 6 &&
            artworkUri == null &&
            length <= 16 * 1024 * 1024) {
          // PICTURE
          final data = await raf.read(length);
          artworkUri = await _extractPicture(
            data,
            sourcePath: file.path,
            artCacheDir: artCacheDir,
          );
        } else {
          final currentPos = await raf.position();
          await raf.setPosition(currentPos + length);
        }
      }

      return FlacMetadata(
        title: title,
        artist: artist,
        album: album,
        genre: genre,
        year: year,
        trackNumber: trackNumber,
        discNumber: discNumber,
        sampleRate: sampleRate,
        durationMs: durationMs,
        artworkUri: artworkUri,
      );
    } on Object {
      return null;
    } finally {
      await raf?.close();
    }
  }

  static Map<String, String> _parseVorbisComments(Uint8List data) {
    final result = <String, String>{};
    if (data.length < 8) return result;
    final bd = ByteData.sublistView(data);
    var offset = 0;
    final vendorLen = bd.getUint32(offset, Endian.little);
    offset += 4 + vendorLen;
    if (offset + 4 > data.length) return result;
    final count = bd.getUint32(offset, Endian.little);
    offset += 4;
    for (var i = 0; i < count && offset + 4 <= data.length; i++) {
      final entryLen = bd.getUint32(offset, Endian.little);
      offset += 4;
      if (offset + entryLen > data.length) break;
      final raw = utf8.decode(
        data.sublist(offset, offset + entryLen),
        allowMalformed: true,
      );
      offset += entryLen;
      final eq = raw.indexOf('=');
      if (eq > 0) {
        final key = raw.substring(0, eq).trim().toUpperCase();
        final value = raw.substring(eq + 1).trim();
        result.putIfAbsent(key, () => value);
      }
    }
    return result;
  }

  static Future<String?> _extractPicture(
    Uint8List data, {
    required String sourcePath,
    Directory? artCacheDir,
  }) async {
    if (data.length < 32) return null;
    final bd = ByteData.sublistView(data);
    var offset = 4; // skip pictureType
    final mimeLen = bd.getUint32(offset, Endian.big);
    offset += 4;
    if (offset + mimeLen + 4 > data.length) return null;
    final mime = ascii
        .decode(data.sublist(offset, offset + mimeLen), allowInvalid: true)
        .toLowerCase();
    offset += mimeLen;
    final descLen = bd.getUint32(offset, Endian.big);
    offset += 4 + descLen + 16; // skip description + width/height/depth/colors
    if (offset + 4 > data.length) return null;
    final picLen = bd.getUint32(offset, Endian.big);
    offset += 4;
    if (picLen <= 0 || offset + picLen > data.length) return null;

    final dir =
        artCacheDir ??
        Directory(
          '${Directory.systemTemp.path}${Platform.pathSeparator}spindle_flac_art',
        );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final ext = mime.contains('png') ? 'png' : 'jpg';
    final key = sourcePath.hashCode.toUnsigned(32).toRadixString(16);
    final outFile = File('${dir.path}${Platform.pathSeparator}$key.$ext');
    await outFile.writeAsBytes(
      data.sublist(offset, offset + picLen),
      flush: true,
    );
    return outFile.uri.toString();
  }

  static String? _nonEmpty(String? v) =>
      (v == null || v.trim().isEmpty) ? null : v.trim();

  static int? _parseLeadingInt(String? v) {
    if (v == null) return null;
    final part = v.split('/').first.trim();
    return int.tryParse(part);
  }

  static int? _parseYear(String? v) {
    if (v == null) return null;
    final match = RegExp(r'\d{4}').firstMatch(v);
    return match == null ? null : int.tryParse(match.group(0)!);
  }
}
