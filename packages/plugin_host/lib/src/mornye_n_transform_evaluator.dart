import 'dart:async';

import 'mornye_ffi_engine.dart';
import 'mornye_runtime_adapter.dart';
import 'sandbox_http_bridge.dart';

/// Evaluates YouTube `n`-parameter throttling transform functions inside the
/// sandboxed `mornye_js` Rust QuickJS-NG isolate with zero network access.
final class MornyeNTransformEvaluator {
  MornyeNTransformEvaluator({this.libraryPath});

  /// Optional explicit path to the `mornye_js` shared library.
  final String? libraryPath;

  MornyeFfiEngine? _engine;
  Future<void>? _initFuture;
  bool _unavailable = false;
  bool _disposed = false;
  String? _lastError;

  /// Last initialization or evaluation error, if any.
  String? get lastError => _lastError;

  static const String _bootstrapScript = r'''
globalThis.__mornye_extension = {
  evalN: function(fnSource, nValue) {
    if (typeof fnSource !== 'string' || typeof nValue !== 'string') {
      return null;
    }
    var m = fnSource.match(/(?:var\s+|function\s+)([A-Za-z0-9_$]+)/);
    if (!m) return null;
    var wrapper = new Function('n', fnSource + '\nreturn ' + m[1] + '(n);');
    var out = wrapper(nValue);
    return out == null ? null : String(out);
  }
};
''';

  Future<void> _ensureInitialized() async {
    if (_disposed || _unavailable) return;
    if (_engine != null && _engine!.isLoaded) return;
    _initFuture ??= () async {
      final engine = MornyeFfiEngine(libraryPath: libraryPath);
      try {
        final host = MornyeHostServices(
          httpBridge: SandboxHttpBridge(allowedDomains: const []),
        );
        await engine.load(_bootstrapScript, host);
        _engine = engine;
      } on Object catch (error) {
        _lastError = 'init: $error';
        _unavailable = true;
        await engine.dispose();
      }
    }();
    await _initFuture;
  }

  /// Evaluates [functionSource] with [nValue], returning `null` if the
  /// sandboxed JS engine is unavailable or evaluation fails.
  Future<String?> call(String functionSource, String nValue) async {
    if (_disposed || _unavailable) return null;
    await _ensureInitialized();
    final engine = _engine;
    if (engine == null || _unavailable || _disposed) return null;
    try {
      final result = await engine.invoke('evalN', [functionSource, nValue]);
      final str = result?.toString();
      return (str == null || str.isEmpty) ? null : str;
    } on Object catch (error) {
      _lastError = 'invoke: $error';
      return null;
    }
  }

  /// Releases the underlying `mornye_js` isolate.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _engine?.dispose();
    _engine = null;
  }
}
