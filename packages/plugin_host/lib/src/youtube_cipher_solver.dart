import 'dart:convert';
import 'dart:io';

import 'package:plugin_host/src/plugin_security.dart';

typedef YouTubeNTransformEvaluator = Future<String?> Function(
  String functionSource,
  String nValue,
);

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
    this.jsEvaluator,
  }) : _http = httpClient;

  final AllowlistedHttpClient _http;
  final File? cacheFile;
  final YouTubeNTransformEvaluator? jsEvaluator;
  final Map<String, List<_CipherOp>> _opsCache = <String, List<_CipherOp>>{};
  final Map<String, int> _stsCache = <String, int>{};
  final Map<String, String> _nFnCache = <String, String>{};
  final Map<String, String> _nValueCache = <String, String>{};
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
        final url = entry.key.toString();
        final value = entry.value;
        List<dynamic>? opsList;
        if (value is List) {
          opsList = value;
        } else if (value is Map) {
          opsList = value['ops'] as List?;
          final sts = (value['sts'] as num?)?.toInt();
          if (sts != null) _stsCache[url] = sts;
          final nFn = value['nFn']?.toString();
          if (nFn != null && nFn.isNotEmpty) _nFnCache[url] = nFn;
        }
        if (opsList == null) continue;
        final ops = <_CipherOp>[];
        for (final item in opsList) {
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
    final urls = <String>{
      ..._opsCache.keys,
      ..._stsCache.keys,
      ..._nFnCache.keys,
    };
    if (file == null || urls.isEmpty) return;
    try {
      await file.parent.create(recursive: true);
      final encoded = <String, Map<String, Object?>>{
        for (final url in urls)
          url: {
            'ops': [
              for (final op in _opsCache[url] ?? const <_CipherOp>[])
                {'k': op.kind.name, 'a': op.arg},
            ],
            if (_stsCache[url] != null) 'sts': _stsCache[url],
            if (_nFnCache[url] != null) 'nFn': _nFnCache[url],
          },
      };
      await file.writeAsString(jsonEncode(encoded), flush: true);
    } on Object {
      // Best-effort disk cache.
    }
  }

  /// Resolves YouTube's `signatureTimestamp` (`sts`) from `base.js` or the
  /// embed page for [videoId]. Returns `null` if unavailable.
  Future<int?> resolveSignatureTimestamp(String videoId) async {
    final jsUrl = await _ensurePlayerLoaded(videoId);
    if (jsUrl != null && _stsCache.containsKey(jsUrl)) {
      return _stsCache[jsUrl];
    }
    return _stsCache[_lastPlayerJsUrl];
  }

  /// Applies the `n`-parameter throttling transform to [url] when [jsEvaluator]
  /// is configured and an `n` query parameter is present.
  Future<Uri> transformStreamUrl({
    required String videoId,
    required Uri url,
  }) async {
    final nValue = url.queryParameters['n'];
    final evaluator = jsEvaluator;
    if (nValue == null || nValue.isEmpty || evaluator == null) {
      return url;
    }
    final jsUrl = await _ensurePlayerLoaded(videoId) ?? _lastPlayerJsUrl;
    if (jsUrl == null) return url;
    final fnSource = _nFnCache[jsUrl];
    if (fnSource == null || fnSource.isEmpty) return url;

    final cacheKey = '$jsUrl|$nValue';
    var transformed = _nValueCache[cacheKey];
    if (transformed == null) {
      try {
        transformed = await evaluator(fnSource, nValue);
        if (transformed != null && transformed.isNotEmpty) {
          if (_nValueCache.length >= 256) {
            _nValueCache.remove(_nValueCache.keys.first);
          }
          _nValueCache[cacheKey] = transformed;
        }
      } on Object {
        return url;
      }
    }
    if (transformed == null || transformed.isEmpty || transformed == nValue) {
      return url;
    }
    final updatedQuery = Map<String, String>.from(url.queryParameters)
      ..['n'] = transformed;
    return url.replace(queryParameters: updatedQuery);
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
    return transformStreamUrl(
      videoId: videoId,
      url: baseUri.replace(queryParameters: updatedQuery),
    );
  }

  Future<List<_CipherOp>?> _resolveOps(String videoId) async {
    final jsUrl = await _ensurePlayerLoaded(videoId);
    if (jsUrl != null && _opsCache.containsKey(jsUrl)) {
      return _opsCache[jsUrl];
    }
    if (_lastPlayerJsUrl != null && _opsCache.containsKey(_lastPlayerJsUrl)) {
      return _opsCache[_lastPlayerJsUrl];
    }
    return null;
  }

  Future<String?> _ensurePlayerLoaded(String videoId) async {
    await _ensureDiskCacheLoaded();
    if (_lastPlayerJsUrl != null &&
        (_opsCache.containsKey(_lastPlayerJsUrl) ||
            _stsCache.containsKey(_lastPlayerJsUrl) ||
            _nFnCache.containsKey(_lastPlayerJsUrl))) {
      return _lastPlayerJsUrl;
    }
    final meta = await _fetchPlayerEmbedMeta(videoId);
    final jsUrl = meta.jsUrl;
    if (jsUrl == null) return null;
    _lastPlayerJsUrl = jsUrl;
    if (meta.sts != null) {
      _stsCache[jsUrl] = meta.sts!;
    }
    if (_opsCache.containsKey(jsUrl) || _stsCache.containsKey(jsUrl)) {
      return jsUrl;
    }

    final resolvedUri = jsUrl.startsWith('http')
        ? Uri.parse(jsUrl)
        : Uri.parse('https://www.youtube.com$jsUrl');
    if (!_http.isHostAllowed(resolvedUri.host)) return jsUrl;

    final jsResp = await _http.get(resolvedUri);
    if (jsResp.statusCode != 200) return jsUrl;

    final ops = _extractCipherOps(jsResp.body);
    if (ops.isNotEmpty) {
      _opsCache[jsUrl] = ops;
    }
    final jsSts = _extractSignatureTimestamp(jsResp.body);
    if (jsSts != null) {
      _stsCache[jsUrl] = jsSts;
    }
    final nFn = _extractNTransformFunction(jsResp.body);
    if (nFn != null && nFn.isNotEmpty) {
      _nFnCache[jsUrl] = nFn;
    }
    await _persistDiskCache();
    return jsUrl;
  }

  Future<({String? jsUrl, int? sts})> _fetchPlayerEmbedMeta(
    String videoId,
  ) async {
    if (!_http.isHostAllowed('www.youtube.com')) {
      return (jsUrl: null, sts: null);
    }
    final resp = await _http.get(
      Uri.parse('https://www.youtube.com/embed/$videoId'),
      headers: const {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
      },
    );
    if (resp.statusCode != 200) return (jsUrl: null, sts: null);
    final body = resp.body;
    final stsMatch = RegExp(r'"sts"\s*:\s*(\d+)').firstMatch(body);
    final sts = stsMatch == null ? null : int.tryParse(stsMatch.group(1)!);
    final patterns = <RegExp>[
      RegExp(r'"PLAYER_JS_URL"\s*:\s*"([^"]+)"'),
      RegExp(r'"jsUrl"\s*:\s*"([^"]+)"'),
      RegExp(r'(/s/player/[A-Za-z0-9_-]+(?:/[A-Za-z0-9_.-]+)*?/base\.js)'),
    ];
    for (final re in patterns) {
      final m = re.firstMatch(body);
      if (m != null && m.groupCount >= 1) {
        return (jsUrl: m.group(1)!.replaceAll(r'\/', '/'), sts: sts);
      }
    }
    return (jsUrl: null, sts: sts);
  }

  static int? _extractSignatureTimestamp(String js) {
    final m = RegExp(r'signatureTimestamp\s*:\s*(\d+)').firstMatch(js);
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  static String? _extractNTransformFunction(String js) {
    final callMatch = RegExp(
      r'\.get\("n"\)\)\s*&&\s*\(\s*\w+\s*=\s*([A-Za-z0-9_$]+)(?:\[\d+\])?\(\s*\w+\s*\)',
    ).firstMatch(js);
    if (callMatch == null) return null;
    final fnName = RegExp.escape(callMatch.group(1)!);
    final declMatch = RegExp(
      '(?:var\\s+$fnName\\s*=\\s*function\\s*\\([^)]*\\)\\s*\\{[\\s\\S]{1,8000}?\\}\\s*;|function\\s+$fnName\\s*\\([^)]*\\)\\s*\\{[\\s\\S]{1,8000}?\\})',
    ).firstMatch(js);
    return declMatch?.group(0);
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
