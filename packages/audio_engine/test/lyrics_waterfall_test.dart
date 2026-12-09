import 'dart:io';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('reads adjacent sidecar .elrc with word-sync before calling LRCLIB', () async {
    final dir = await Directory.systemTemp.createTemp('lyrics_waterfall_');
    addTearDown(() => dir.delete(recursive: true));

    final audioFile = File('${dir.path}/song.flac');
    await audioFile.writeAsBytes(const [1, 2, 3]);
    final elrcFile = File('${dir.path}/song.elrc');
    await elrcFile.writeAsString(
      '[00:01.00]<00:01.00>Hello <00:01.50>world\n[00:03.00]<00:03.00>Again',
    );

    var networkCalls = 0;
    final lrclib = LrclibClient(
      client: MockClient((_) async {
        networkCalls++;
        return http.Response('null', 404);
      }),
    );

    final waterfall = LyricsWaterfall(lrclibClient: lrclib);
    final payload = await waterfall.fetch(
      Track(
        id: '1',
        title: 'Song',
        artist: 'Artist',
        uri: Uri.file(audioFile.path),
      ),
    );

    expect(networkCalls, 0);
    expect(payload, isNotNull);
    expect(payload!.hasWordSync, isTrue);
    expect(payload.source, 'sidecar');
    expect(payload.lines, hasLength(2));
    expect(payload.lines.first.words, hasLength(2));
    expect(payload.lines.first.words.first.text, 'Hello');
    expect(payload.lines.first.words.last.text, 'world');
  });

  test('prefers embedded lyrics over sidecar and network', () async {
    final waterfall = LyricsWaterfall(
      lrclibClient: LrclibClient(
        client: MockClient((_) async => http.Response('null', 404)),
      ),
      embeddedLyricsReader: (_) async => '[00:02.00]Embedded line',
    );

    final payload = await waterfall.fetch(
      const Track(id: '1', title: 'Song', artist: 'Artist'),
    );

    expect(payload, isNotNull);
    expect(payload!.source, 'embedded');
    expect(payload.lines.single.text, 'Embedded line');
  });

  test('falls back to LRCLIB when embedded and sidecar miss', () async {
    final waterfall = LyricsWaterfall(
      lrclibClient: LrclibClient(
        client: MockClient((_) async {
          return http.Response(
            '[{"syncedLyrics":"[00:05.00]From LRCLIB","instrumental":false}]',
            200,
          );
        }),
      ),
    );

    final payload = await waterfall.fetch(
      const Track(id: '1', title: 'Song', artist: 'Artist'),
    );

    expect(payload, isNotNull);
    expect(payload!.source, 'lrclib');
    expect(payload.lines.single.text, 'From LRCLIB');
  });
}
