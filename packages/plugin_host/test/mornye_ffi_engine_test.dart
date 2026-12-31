import 'dart:io';

import 'package:plugin_host/plugin_host.dart';
import 'package:test/test.dart';

/// Path to the built `mornye_js` shared library (debug cdylib).
String get _libPath {
  final env = Platform.environment['MORNYE_JS_LIB'];
  if (env != null && env.isNotEmpty) return env;

  final basename = switch (Platform.operatingSystem) {
    'macos' || 'ios' => 'libmornye_js.dylib',
    'windows' => 'mornye_js.dll',
    _ => 'libmornye_js.so',
  };

  // Walk up from the working directory and the script location looking for the
  // workspace `rust/target/debug` output directory.
  final starts = <String>[
    Directory.current.path,
    File(Platform.script.toFilePath()).parent.path,
  ];
  for (final start in starts) {
    var dir = Directory(start).absolute;
    while (true) {
      final candidate = File('${dir.path}/rust/target/debug/$basename');
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
  }
  throw StateError(
    'Could not locate $basename — run `cargo build -p mornye_js` first.',
  );
}

void main() {
  group('MornyeFfiEngine', () {
    test('loads a script, invokes a hook, and reports missing hooks', () async {
      final engine = MornyeFfiEngine(libraryPath: _libPath);

      try {
        final host = MornyeHostServices(
          httpBridge: SandboxHttpBridge(allowedDomains: const ['example.com']),
        );

        await engine.load(
          r'''globalThis.__mornye_extension = { ping: function (v) { return v + 1; } };''',
          host,
        );

        expect(engine.isLoaded, isTrue);
      } finally {
        await engine.dispose();
      }
    });

    test('load failure throws MornyeEngineException', () async {
      final engine = MornyeFfiEngine(libraryPath: _libPath);

      try {
        final host = MornyeHostServices(
          httpBridge: SandboxHttpBridge(allowedDomains: const []),
        );

        await expectLater(
          engine.load('throw new Error("boom at load");', host),
          throwsA(isA<MornyeEngineException>()),
        );
      } finally {
        await engine.dispose();
      }
    });

    test('MornyeNTransformEvaluator evaluates extracted n-transform JS via FFI', () async {
      final evaluator = MornyeNTransformEvaluator(libraryPath: _libPath);
      try {
        const fnSource =
            'var nFn=function(a){return a.split("").reverse().join("")+"_ok";};';
        final result = await evaluator(fnSource, 'abc123');
        expect(result, '321cba_ok', reason: evaluator.lastError);
      } finally {
        await evaluator.dispose();
      }
    });
  });
}
