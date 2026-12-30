import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core_domain/core_domain.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

/// Compile-time F-Droid distribution flag (`--dart-define=FDROID=true`).
const bool kIsFdroidBuild = bool.fromEnvironment('FDROID', defaultValue: false);

/// Persisted updater preferences and throttling state.
final class UpdateCheckPrefs {
  const UpdateCheckPrefs({
    this.autoCheckUpdates = true,
    this.includePrereleases = false,
    this.lastCheckedAt,
    this.lastNotifiedTag,
  });

  factory UpdateCheckPrefs.fromJson(Map<String, dynamic> json) =>
      UpdateCheckPrefs(
        autoCheckUpdates: json['autoCheckUpdates'] as bool? ?? true,
        includePrereleases: json['includePrereleases'] as bool? ?? false,
        lastCheckedAt: json['lastCheckedAtMs'] is int
            ? DateTime.fromMillisecondsSinceEpoch(
                json['lastCheckedAtMs'] as int,
                isUtc: true,
              )
            : null,
        lastNotifiedTag: json['lastNotifiedTag'] as String?,
      );

  final bool autoCheckUpdates;
  final bool includePrereleases;
  final DateTime? lastCheckedAt;
  final String? lastNotifiedTag;

  UpdateCheckPrefs copyWith({
    bool? autoCheckUpdates,
    bool? includePrereleases,
    DateTime? lastCheckedAt,
    String? lastNotifiedTag,
  }) => UpdateCheckPrefs(
    autoCheckUpdates: autoCheckUpdates ?? this.autoCheckUpdates,
    includePrereleases: includePrereleases ?? this.includePrereleases,
    lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    lastNotifiedTag: lastNotifiedTag ?? this.lastNotifiedTag,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'autoCheckUpdates': autoCheckUpdates,
    'includePrereleases': includePrereleases,
    if (lastCheckedAt != null)
      'lastCheckedAtMs': lastCheckedAt!.toUtc().millisecondsSinceEpoch,
    if (lastNotifiedTag != null) 'lastNotifiedTag': lastNotifiedTag,
  };
}

/// GitHub Releases implementation of [AppUpdateRepository] with compile-time
/// F-Droid exclusion, platform/ABI asset matching, and SHA-256 verification.
final class GitHubReleasesUpdateRepository implements AppUpdateRepository {
  GitHubReleasesUpdateRepository({
    this.owner = 'prit-007',
    this.repo = 'Spindle',
    this.prefsFile,
    bool? isFdroidBuild,
    http.Client? httpClient,
  }) : isFdroidBuild = isFdroidBuild ?? kIsFdroidBuild,
       _client = httpClient ?? http.Client(),
       _ownsClient = httpClient == null;

  final String owner;
  final String repo;
  final File? prefsFile;
  final bool isFdroidBuild;
  final http.Client _client;
  final bool _ownsClient;

  /// Reads persisted [UpdateCheckPrefs], returning defaults when missing.
  Future<UpdateCheckPrefs> loadPrefs() async {
    final file = prefsFile;
    if (file == null || !await file.exists()) {
      return const UpdateCheckPrefs();
    }
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map<String, dynamic>) {
        return UpdateCheckPrefs.fromJson(decoded);
      }
    } on Object {
      // Ignore corrupt update prefs and fall back to defaults.
    }
    return const UpdateCheckPrefs();
  }

  /// Persists [prefs] atomically.
  Future<void> savePrefs(UpdateCheckPrefs prefs) async {
    final file = prefsFile;
    if (file == null) return;
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(prefs.toJson()));
    await tmp.rename(file.path);
  }

  @override
  Future<AppReleaseInfo?> fetchLatestRelease({
    bool includePrereleases = false,
    String? targetPlatform,
    String? targetArch,
  }) async {
    if (isFdroidBuild) return null;

    final uri = Uri.https(
      'api.github.com',
      includePrereleases
          ? '/repos/$owner/$repo/releases'
          : '/repos/$owner/$repo/releases/latest',
      includePrereleases ? const {'per_page': '5'} : null,
    );

    final response = await _client.get(
      uri,
      headers: const {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'Spindle-Updater/1.0',
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return null;
    }

    final decoded = jsonDecode(response.body);
    Map<String, dynamic>? releaseJson;
    if (decoded is Map<String, dynamic>) {
      releaseJson = decoded;
    } else if (decoded is List<dynamic> && decoded.isNotEmpty) {
      for (final item in decoded) {
        if (item is Map<String, dynamic> && (item['draft'] != true)) {
          releaseJson = item;
          break;
        }
      }
    }
    if (releaseJson == null) return null;

    final tagName = (releaseJson['tag_name'] as String?)?.trim() ?? '';
    if (tagName.isEmpty) return null;
    final version = tagName.startsWith('v') || tagName.startsWith('V')
        ? tagName.substring(1)
        : tagName;
    final changelog = (releaseJson['body'] as String?) ?? '';
    final publishedRaw = releaseJson['published_at'] as String?;
    final publishedAt =
        (publishedRaw != null ? DateTime.tryParse(publishedRaw) : null) ??
        DateTime.now().toUtc();
    final isPrerelease = releaseJson['prerelease'] as bool? ?? false;

    final platform = (targetPlatform ?? Platform.operatingSystem).toLowerCase();
    final arch = (targetArch ?? _defaultArch()).toLowerCase();
    final assets =
        (releaseJson['assets'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .toList(growable: false) ??
        const <Map<String, dynamic>>[];

    final matched = _matchAsset(assets, platform: platform, arch: arch);
    final assetName = matched?['name'] as String?;
    final downloadUrl = matched?['browser_download_url'] as String?;
    final digestRaw = matched?['digest'] as String?;
    String? sha = _normalizeDigest(digestRaw);
    if (sha == null && assetName != null) {
      sha = _extractShaFromChangelog(changelog, assetName);
    }

    return AppReleaseInfo(
      version: version,
      tagName: tagName,
      changelog: changelog,
      publishedAt: publishedAt,
      assetUrl: downloadUrl == null ? null : Uri.tryParse(downloadUrl),
      assetName: assetName,
      assetSha256: sha,
      isPrerelease: isPrerelease,
    );
  }

  /// Downloads [release.assetUrl] to [targetDir] with progress callbacks and
  /// verifies SHA-256 against [release.assetSha256] when provided.
  Future<File> downloadAndVerifyAsset(
    AppReleaseInfo release,
    Directory targetDir, {
    void Function(double progress)? onProgress,
  }) async {
    if (isFdroidBuild) {
      throw StateError('In-app self-update is disabled in F-Droid builds.');
    }
    final url = release.assetUrl;
    if (url == null) {
      throw StateError('Release ${release.tagName} has no downloadable asset.');
    }
    await targetDir.create(recursive: true);
    final safeName = (release.assetName ?? 'spindle-update.bin').replaceAll(
      RegExp(r'[^a-zA-Z0-9._-]'),
      '_',
    );
    final target = File('${targetDir.path}${Platform.pathSeparator}$safeName');
    final part = File('${target.path}.part');
    if (await part.exists()) {
      await part.delete();
    }

    final req = http.Request('GET', url)
      ..headers['User-Agent'] = 'Spindle-Updater/1.0';
    final resp = await _client.send(req);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException(
        'HTTP ${resp.statusCode} downloading ${release.tagName}',
        uri: url,
      );
    }

    final total = resp.contentLength ?? 0;
    var received = 0;
    final bytesBuffer = <int>[];
    final sink = part.openWrite();
    try {
      await for (final chunk in resp.stream) {
        sink.add(chunk);
        bytesBuffer.addAll(chunk);
        received += chunk.length;
        if (total > 0) {
          onProgress?.call((received / total).clamp(0.0, 1.0));
        }
      }
    } finally {
      await sink.flush();
      await sink.close();
    }

    final expectedSha = release.assetSha256?.trim().toLowerCase();
    if (expectedSha != null && expectedSha.isNotEmpty) {
      final actualSha = sha256.convert(bytesBuffer).toString().toLowerCase();
      if (actualSha != expectedSha) {
        if (await part.exists()) {
          await part.delete();
        }
        throw StateError(
          'SHA-256 mismatch for $safeName: expected $expectedSha, got $actualSha',
        );
      }
    }

    await part.rename(target.path);
    onProgress?.call(1.0);
    return target;
  }

  static Map<String, dynamic>? _matchAsset(
    List<Map<String, dynamic>> assets, {
    required String platform,
    required String arch,
  }) {
    bool isChecksum(String name) =>
        name.endsWith('.sha256') || name.endsWith('.sig');

    final candidates = assets.where((a) {
      final name = (a['name'] as String?)?.toLowerCase() ?? '';
      return name.isNotEmpty && !isChecksum(name);
    }).toList();

    if (platform == 'android') {
      final apks = candidates
          .where((a) => (a['name'] as String).toLowerCase().endsWith('.apk'))
          .toList();
      if (apks.isEmpty) return null;
      for (final a in apks) {
        if ((a['name'] as String).toLowerCase().contains(arch)) return a;
      }
      for (final a in apks) {
        if ((a['name'] as String).toLowerCase().contains('universal')) return a;
      }
      return apks.first;
    }

    if (platform == 'linux') {
      for (final ext in const ['.appimage', '.tar.gz']) {
        for (final a in candidates) {
          if ((a['name'] as String).toLowerCase().endsWith(ext)) return a;
        }
      }
    } else if (platform == 'windows') {
      for (final ext in const ['.exe', '.msix', '.zip']) {
        for (final a in candidates) {
          if ((a['name'] as String).toLowerCase().endsWith(ext)) return a;
        }
      }
    } else if (platform == 'macos') {
      for (final a in candidates) {
        if ((a['name'] as String).toLowerCase().endsWith('.dmg')) return a;
      }
    }
    return null;
  }

  static String? _normalizeDigest(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim().toLowerCase();
    if (trimmed.startsWith('sha256:')) {
      final hex = trimmed.substring(7);
      return RegExp(r'^[a-f0-9]{64}$').hasMatch(hex) ? hex : null;
    }
    return RegExp(r'^[a-f0-9]{64}$').hasMatch(trimmed) ? trimmed : null;
  }

  static String? _extractShaFromChangelog(String body, String assetName) {
    final escaped = RegExp.escape(assetName);
    final lineMatch = RegExp('([a-fA-F0-9]{64})\\s+\\*?.*$escaped')
        .firstMatch(body);
    if (lineMatch != null) return lineMatch.group(1)!.toLowerCase();
    final rhsMatch = RegExp('$escaped[^a-fA-F0-9]*([a-fA-F0-9]{64})')
        .firstMatch(body);
    return rhsMatch?.group(1)?.toLowerCase();
  }

  static String _defaultArch() {
    final ver = Platform.version.toLowerCase();
    if (ver.contains('arm64') || ver.contains('aarch64')) return 'arm64-v8a';
    if (ver.contains('arm')) return 'armeabi-v7a';
    return 'x86_64';
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
