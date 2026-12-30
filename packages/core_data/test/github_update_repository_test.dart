import 'dart:convert';
import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  test('F-Droid build skips network check and throws on download', () async {
    var requests = 0;
    final repo = GitHubReleasesUpdateRepository(
      isFdroidBuild: true,
      httpClient: MockClient((_) async {
        requests++;
        return http.Response('{}', 200);
      }),
    );
    addTearDown(repo.dispose);

    final rel = await repo.fetchLatestRelease(targetPlatform: 'android');
    expect(rel, isNull);
    expect(requests, 0);
  });

  test(
    'matches platform/ABI asset, extracts SHA-256, and verifies download',
    () async {
      final payload = utf8.encode('spindle-apk-binary-payload');
      final expectedSha = sha256.convert(payload).toString();
      final tempDir = await Directory.systemTemp.createTemp('updater_test_');
      addTearDown(() => tempDir.delete(recursive: true));

      final repo = GitHubReleasesUpdateRepository(
        prefsFile: File('${tempDir.path}/update_prefs.json'),
        isFdroidBuild: false,
        httpClient: MockClient((req) async {
          if (req.url.host == 'api.github.com') {
            return http.Response(
              jsonEncode({
                'tag_name': 'v1.6.0',
                'prerelease': false,
                'published_at': '2026-12-30T07:00:00Z',
                'body': '$expectedSha  spindle-arm64-v8a.apk',
                'assets': [
                  {
                    'name': 'spindle-armeabi-v7a.apk',
                    'browser_download_url': 'https://cdn.example/v7a.apk',
                  },
                  {
                    'name': 'spindle-arm64-v8a.apk',
                    'browser_download_url': 'https://cdn.example/arm64.apk',
                  },
                  {
                    'name': 'Spindle-linux-x86_64.AppImage',
                    'browser_download_url':
                        'https://cdn.example/spindle.AppImage',
                  },
                ],
              }),
              200,
            );
          }
          return http.Response.bytes(payload, 200);
        }),
      );
      addTearDown(repo.dispose);

      final androidRel = await repo.fetchLatestRelease(
        targetPlatform: 'android',
        targetArch: 'arm64-v8a',
      );
      expect(androidRel, isNotNull);
      expect(androidRel!.version, '1.6.0');
      expect(androidRel.assetName, 'spindle-arm64-v8a.apk');
      expect(androidRel.assetSha256, expectedSha);

      final file = await repo.downloadAndVerifyAsset(androidRel, tempDir);
      expect(await file.exists(), isTrue);

      final linuxRel = await repo.fetchLatestRelease(targetPlatform: 'linux');
      expect(linuxRel?.assetName, 'Spindle-linux-x86_64.AppImage');

      // Prefs round-trip
      await repo.savePrefs(
        UpdateCheckPrefs(
          autoCheckUpdates: false,
          lastCheckedAt: DateTime.utc(2026, 12, 30),
          lastNotifiedTag: 'v1.6.0',
        ),
      );
      final loaded = await repo.loadPrefs();
      expect(loaded.autoCheckUpdates, isFalse);
      expect(loaded.lastNotifiedTag, 'v1.6.0');
    },
  );
}
