import 'dart:convert';
import 'dart:io';

import 'package:plugin_host/src/plugin_security.dart';

enum _CipherOpKind { reverse, splice, swap }

final class _CipherOp {
  const _CipherOp(this.kind, this.arg);
  final _CipherOpKind kind;
  final int arg;
}

/// Deciphers YouTube `signatureCipher` / `cipher` stream formats using the
/// player JavaScript (`base.js`) referenced by YouTube's embed/player page.
///
/// Caches extracted operation sequences by `playerJsUrl` so subsequent
/// resolutions decipher in-memory without re-fetching `base.js`.
class YouTubeCipherSolver {
  YouTubeCipherSolver({
    required AllowlistedHttpClient httpClient,
    this.cacheFile,
  }) : _http = httpClient;

  final AllowlistedHttpClient _http;
  final File? cacheFile;
  final Map<String, List<_CipherOp>> _opsCache = <String, List<_CipherOp>>{};
  String? _lastPlayerJsUrl;
  bool _diskLoaded = false;

  Future<void> _ensureDiskCacheLoaded() async {
    if (_diskLoaded) return;
    _diskLoaded = true;
    final file = cacheFile;
    if (file == null) return;
    try {
      if (!await file.exists()) return;
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map) return;
      for (final entry in raw.entries) {
        final list = entry.value;
        if (list is! List) continue;
        final ops = <_CipherOp>[];
        for (final item in list) {
          if (item is! Map) continue;
          final kindName = item['k']?.toString();
          final arg = (item['a'] as num?)?.toInt();
          final kind = _CipherOpKind.values
              .where((k) => k.name == kindName)
              .firstOrNull;
          if (kind != null && arg != null) {
            ops.add(_CipherOp(kind, arg));
          }
        }
        if (ops.isNotEmpty) {
          final url = entry.key.toString();
          _opsCache[url] = ops;
          _lastPlayerJsUrl ??= url;
        }
      }
    } on Object {
      // Ignore corrupt disk cache; will re-extract from player.js.
    }
  }

  Future<void> _persistDiskCache() async {
    final file = cacheFile;
    if (file == null || _opsCache.isEmpty) return;
    try {
      await file.parent.create(recursive: true);
      final encoded = <String, List<Map<String, Object>>>{
        for (final entry in _opsCache.entries)
          entry.key: [
            for (final op in entry.value) {'k': op.kind.name, 'a': op.arg},
          ],
      };
      await file.writeAsString(jsonEncode(encoded), flush: true);
    } on Object {
      // Best-effort disk cache.
    }
  }

  /// Deciphers [signatureCipher] (e.g. `s=...&sp=sig&url=...`) for [videoId].
  /// Returns `null` if the cipher string or player.js cannot be parsed.
  Future<Uri?> decipherFormatUrl({
    required String videoId,
    required String signatureCipher,
  }) async {
    final params = Uri.splitQueryString(signatureCipher);
    final rawUrl = params['url'];
    final sig = params['s'];
    if (rawUrl == null || rawUrl.isEmpty) return null;
    final baseUri = Uri.tryParse(rawUrl);
    if (baseUri == null) return null;
    if (sig == null || sig.isEmpty) return baseUri;

    final ops = await _resolveOps(videoId);
    if (ops == null || ops.isEmpty) return null;

    final deciphered = _applyOps(sig, ops);
    final sigParam = (params['sp']?.isNotEmpty ?? false)
        ? params['sp']!
        : 'sig';
    final updatedQuery = Map<String, String>.from(baseUri.queryParameters)
      ..[sigParam] = deciphered;
    return baseUri.replace(queryParameters: updatedQuery);
  }

  Future<List<_CipherOp>?> _resolveOps(String videoId) async {
    await _ensureDiskCacheLoaded();
    if (_lastPlayerJsUrl != null && _opsCache.containsKey(_lastPlayerJsUrl)) {
      return _opsCache[_lastPlayerJsUrl];
    }
    final jsUrl = await _fetchPlayerJsUrl(videoId);
    if (jsUrl == null) return null;
    _lastPlayerJsUrl = jsUrl;
    if (_opsCache.containsKey(jsUrl)) return _opsCache[jsUrl];

    final resolvedUri = jsUrl.startsWith('http')
        ? Uri.parse(jsUrl)
        : Uri.parse('https://www.youtube.com$jsUrl');
    if (!_http.isHostAllowed(resolvedUri.host)) return null;

    final jsResp = await _http.get(resolvedUri);
    if (jsResp.statusCode != 200) return null;

    final ops = _extractCipherOps(jsResp.body);
    if (ops.isEmpty) return null;
    _opsCache[jsUrl] = ops;
    await _persistDiskCache();
    return ops;
  }

  Future<String?> _fetchPlayerJsUrl(String videoId) async {
    if (!_http.isHostAllowed('www.youtube.com')) return null;
    final resp = await _http.get(
      Uri.parse('https://www.youtube.com/embed/$videoId'),
      headers: const {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
      },
    );
    if (resp.statusCode != 200) return null;
    final body = resp.body;
    final patterns = <RegExp>[
      RegExp(r'"PLAYER_JS_URL"\s*:\s*"([^"]+)"'),
      RegExp(r'"jsUrl"\s*:\s*"([^"]+)"'),
      RegExp(r'(/s/player/[A-Za-z0-9_-]+(?:/[A-Za-z0-9_.-]+)*?/base\.js)'),
    ];
    for (final re in patterns) {
      final m = re.firstMatch(body);
      if (m != null && m.groupCount >= 1) {
        return m.group(1)!.replaceAll(r'\/', '/');
      }
    }
    return null;
  }

  /// Extracts the ordered cipher operations from a YouTube `base.js` source.
  static List<_CipherOp> _extractCipherOps(String js) {
    // Match `function(a){a=a.split("");OBJ.fn(a,N);...return a.join("")}`
    final fnMatch = RegExp(
      r'function\s*\(\w+\)\s*\{\s*\w+\s*=\s*\w+\.split\(""\)\s*;([\s\S]{1,1200}?)return\s+\w+\.join\(""\)\s*;?\s*\}',
    ).firstMatch(js);
    if (fnMatch == null) return const [];
    final body = fnMatch.group(1)!;

    // Identify the helper object name from the first call `Helper.method(a, ...)`
    final callMatches = RegExp(
      r'([A-Za-z0-9_$]+)\.([A-Za-z0-9_$]+)\(\s*\w+(?:\s*,\s*(\d+))?\s*\)',
    ).allMatches(body).toList(growable: false);
    if (callMatches.isEmpty) return const [];

    final helperName = RegExp.escape(callMatches.first.group(1)!);
    final helperMatch = RegExp(
      'var\\s+$helperName\\s*=\\s*\\{([\\s\\S]{1,1200}?)\\}\\s*;',
    ).firstMatch(js);
    if (helperMatch == null) return const [];
    final helperBody = helperMatch.group(1)!;

    final methodKinds = <String, _CipherOpKind>{};
    final methodRegex = RegExp(
      r'([A-Za-z0-9_$]+)\s*:\s*function\s*\([^)]*\)\s*\{([^}]*)\}',
    );
    for (final m in methodRegex.allMatches(helperBody)) {
      final name = m.group(1)!;
      final impl = m.group(2)!;
      if (impl.contains('.reverse(')) {
        methodKinds[name] = _CipherOpKind.reverse;
      } else if (impl.contains('.splice(')) {
        methodKinds[name] = _CipherOpKind.splice;
      } else if (impl.contains('%') || impl.contains('[0]')) {
        methodKinds[name] = _CipherOpKind.swap;
      }
    }

    final ops = <_CipherOp>[];
    for (final call in callMatches) {
      final methodName = call.group(2)!;
      final kind = methodKinds[methodName];
      if (kind == null) continue;
      final arg = int.tryParse(call.group(3) ?? '0') ?? 0;
      ops.add(_CipherOp(kind, arg));
    }
    return ops;
  }

  static String _applyOps(String input, List<_CipherOp> ops) {
    final chars = input.split('');
    for (final op in ops) {
      switch (op.kind) {
        case _CipherOpKind.reverse:
          var left = 0;
          var right = chars.length - 1;
          while (left < right) {
            final tmp = chars[left];
            chars[left] = chars[right];
            chars[right] = tmp;
            left++;
            right--;
          }
        case _CipherOpKind.splice:
          final count = op.arg.clamp(0, chars.length);
          chars.removeRange(0, count);
        case _CipherOpKind.swap:
          if (chars.isNotEmpty) {
            final idx = op.arg % chars.length;
            final tmp = chars[0];
            chars[0] = chars[idx];
            chars[idx] = tmp;
          }
      }
    }
    return chars.join();
  }
}
