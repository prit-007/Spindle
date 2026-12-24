import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:core_data/src/flac_metadata_reader.dart';
import 'package:test/test.dart';

Uint8List _uint32BE(int v) =>
    Uint8List(4)..buffer.asByteData().setUint32(0, v, Endian.big);

Uint8List _uint32LE(int v) =>
    Uint8List(4)..buffer.asByteData().setUint32(0, v, Endian.little);

Uint8List _buildFlacBytes({
  required int sampleRate,
  required int totalSamples,
  required Map<String, String> tags,
  required List<int> pictureBytes,
}) {
  final out = BytesBuilder();
  out.add(ascii.encode('fLaC'));

  // 1. STREAMINFO (type 0, length 34, not last)
  final streamInfo = Uint8List(34);
  // Bytes 10..17 hold: sampleRate (20 bits), channels-1 (3 bits), bps-1 (5 bits), totalSamples (36 bits)
  final packed =
      ((sampleRate & 0xFFFFF) << 44) |
      ((1 & 0x7) << 41) | // 2 channels
      ((15 & 0x1F) << 36) | // 16-bit
      (totalSamples & 0xFFFFFFFFF);
  ByteData.sublistView(streamInfo).setUint64(10, packed, Endian.big);
  out.addByte(0x00); // type 0, not last
  out.add([0, 0, 34]);
  out.add(streamInfo);

  // 2. VORBIS_COMMENT (type 4, not last)
  final vc = BytesBuilder();
  final vendor = utf8.encode('test');
  vc.add(_uint32LE(vendor.length));
  vc.add(vendor);
  vc.add(_uint32LE(tags.length));
  for (final e in tags.entries) {
    final entryBytes = utf8.encode('${e.key}=${e.value}');
    vc.add(_uint32LE(entryBytes.length));
    vc.add(entryBytes);
  }
  final vcBytes = vc.toBytes();
  out.addByte(0x04);
  out.add([
    (vcBytes.length >> 16) & 0xFF,
    (vcBytes.length >> 8) & 0xFF,
    vcBytes.length & 0xFF,
  ]);
  out.add(vcBytes);

  // 3. PICTURE (type 6, last block -> 0x86)
  final pic = BytesBuilder();
  pic.add(_uint32BE(3)); // front cover
  final mime = ascii.encode('image/png');
  pic.add(_uint32BE(mime.length));
  pic.add(mime);
  pic.add(_uint32BE(0)); // description
  pic.add(_uint32BE(1)); // width
  pic.add(_uint32BE(1)); // height
  pic.add(_uint32BE(24)); // depth
  pic.add(_uint32BE(0)); // colors
  pic.add(_uint32BE(pictureBytes.length));
  pic.add(pictureBytes);
  final picBytes = pic.toBytes();
  out.addByte(0x86);
  out.add([
    (picBytes.length >> 16) & 0xFF,
    (picBytes.length >> 8) & 0xFF,
    picBytes.length & 0xFF,
  ]);
  out.add(picBytes);

  return out.toBytes();
}

void main() {
  test('FlacMetadataReader extracts Vorbis tags, duration, sampleRate, and embedded cover art', () async {
    final tempDir = await Directory.systemTemp.createTemp('flac_meta_test_');
    addTearDown(() => tempDir.delete(recursive: true));

    final flacFile = File('${tempDir.path}/starlight.flac');
    await flacFile.writeAsBytes(
      _buildFlacBytes(
        sampleRate: 44100,
        totalSamples: 441000,
        tags: {
          'TITLE': 'Starlight',
          'ARTIST': 'Muse',
          'ALBUM': 'Black Holes and Revelations',
          'GENRE': 'Alternative Rock',
          'TRACKNUMBER': '2/11',
          'DATE': '2006-07-03',
        },
        pictureBytes: const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
      ),
    );

    final artDir = Directory('${tempDir.path}/art');
    final meta = await FlacMetadataReader.read(flacFile, artCacheDir: artDir);
    expect(meta, isNotNull);
    expect(meta!.title, 'Starlight');
    expect(meta.artist, 'Muse');
    expect(meta.album, 'Black Holes and Revelations');
    expect(meta.genre, 'Alternative Rock');
    expect(meta.trackNumber, 2);
    expect(meta.year, 2006);
    expect(meta.sampleRate, 44100);
    expect(meta.durationMs, 10000);
    expect(meta.artworkUri, isNotNull);
    final artFile = File.fromUri(Uri.parse(meta.artworkUri!));
    expect(await artFile.exists(), isTrue);
  });
}
