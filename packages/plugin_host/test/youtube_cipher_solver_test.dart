import 'dart:convert';
import 'dart:io';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:test/test.dart';

const _samplePlayerJs = '''
var _yt_player = {};
var Qz = {
  ab: function(a) { a.reverse() },
  cd: function(a, b) { a.splice(0, b) },
  ef: function(a, b) { var c = a[0]; a[0] = a[b % a.length]; a[b % a.length] = c }
};
var decipherSig = function(a) {
  a = a.split("");
  Qz.ef(a, 2);
  Qz.ab(a);
  Qz.cd(a, 1);
  return a.join("");
};
''';

void main() {
  group('YouTubeCipherSolver', () {
    test('deciphers signatureCipher using extracted player.js operations and caches player.js', () async {
      var playerJsFetches = 0;
      final mockClient = MockClient((request) async {
        if (request.url.path == '/embed/vid123') {
          return http.Response(
            '<script>ytcfg.set({"PLAYER_JS_URL":"/s/player/abc123/base.js"});</script>',
            200,
          );
        }
        if (request.url.path == '/s/player/abc123/base.js') {
          playerJsFetches++;
          return http.Response(_samplePlayerJs, 200);
        }
        return http.Response('not found', 404);
      });

      final solver = YouTubeCipherSolver(
        httpClient: AllowlistedHttpClient(
          allowedDomains: const {'www.youtube.com', 'music.youtube.com'},
          inner: mockClient,
        ),
      );

      // Input signature: "abcde"
      // ef(2): "cbade"
      // ab(reverse): "edabc"
      // cd(1): "dabc"
      final cipher =
          's=abcde&sp=sig&url=${Uri.encodeComponent('https://rr1.googlevideo.com/videoplayback?itag=251&n=origN')}';

      final url1 = await solver.decipherFormatUrl(
        videoId: 'vid123',
        signatureCipher: cipher,
      );
      final url2 = await solver.decipherFormatUrl(
        videoId: 'vid123',
        signatureCipher: cipher,
      );

      expect(url1, isNotNull);
      expect(url1!.queryParameters['sig'], 'dabc');
      expect(url1.queryParameters['itag'], '251');
      expect(url2?.toString(), url1.toString());
      expect(playerJsFetches, 1);
    });

    test('YtMusicPlugin.resolveStream deciphers signatureCipher formats when direct url is absent', () async {
      final mockClient = MockClient((request) async {
        if (request.url.path == '/youtubei/v1/player') {
          return http.Response(
            jsonEncode({
              'playabilityStatus': {'status': 'OK'},
              'streamingData': {
                'adaptiveFormats': [
                  {
                    'itag': 251,
                    'mimeType': 'audio/webm; codecs="opus"',
                    'bitrate': 160000,
                    'signatureCipher':
                        's=abcde&sp=sig&url=${Uri.encodeComponent('https://rr1.googlevideo.com/videoplayback?itag=251')}',
                  },
                ],
              },
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path == '/embed/vidCipher') {
          return http.Response(
            '<script>ytcfg.set({"PLAYER_JS_URL":"/s/player/abc123/base.js"});</script>',
            200,
          );
        }
        if (request.url.path == '/s/player/abc123/base.js') {
          return http.Response(_samplePlayerJs, 200);
        }
        return http.Response('unexpected', 500);
      });

      final plugin = YtMusicPlugin(
        httpClient: AllowlistedHttpClient(
          allowedDomains: const {'www.youtube.com', 'music.youtube.com'},
          inner: mockClient,
        ),
      );

      final resolved = await plugin.resolveStream(
        'vidCipher',
        preferred: AudioQuality.high,
      );
      expect(resolved.url.queryParameters['sig'], 'dabc');
      expect(resolved.codec, 'opus');
      expect(resolved.bitrateKbps, 160);
    });

    test('persists cipher ops to disk cacheFile and reuses across instances without HTTP', () async {
      final tmpDir = await Directory.systemTemp.createTemp('yt_cipher_cache_');
      addTearDown(() => tmpDir.delete(recursive: true));
      final cacheFile = File('${tmpDir.path}/cipher_ops.json');

      var httpCalls = 0;
      final mock1 = MockClient((request) async {
        httpCalls++;
        if (request.url.path == '/embed/vidDisk') {
          return http.Response(
            '<script>ytcfg.set({"PLAYER_JS_URL":"/s/player/disk1/base.js"});</script>',
            200,
          );
        }
        if (request.url.path == '/s/player/disk1/base.js') {
          return http.Response(_samplePlayerJs, 200);
        }
        return http.Response('not found', 404);
      });

      final solver1 = YouTubeCipherSolver(
        httpClient: AllowlistedHttpClient(
          allowedDomains: const {'www.youtube.com'},
          inner: mock1,
        ),
        cacheFile: cacheFile,
      );
      final cipher =
          's=abcde&sp=sig&url=${Uri.encodeComponent('https://rr1.googlevideo.com/videoplayback?itag=251')}';
      final url1 = await solver1.decipherFormatUrl(
        videoId: 'vidDisk',
        signatureCipher: cipher,
      );
      expect(url1?.queryParameters['sig'], 'dabc');
      expect(httpCalls, 2);
      expect(await cacheFile.exists(), isTrue);

      // Fresh solver instance with a mock that fails all HTTP calls must still
      // decipher using the persisted disk cache.
      final solver2 = YouTubeCipherSolver(
        httpClient: AllowlistedHttpClient(
          allowedDomains: const {'www.youtube.com'},
          inner: MockClient((_) async => http.Response('offline', 500)),
        ),
        cacheFile: cacheFile,
      );
      final url2 = await solver2.decipherFormatUrl(
        videoId: 'vidDisk',
        signatureCipher: cipher,
      );
      expect(url2?.queryParameters['sig'], 'dabc');
    });
  });
}
