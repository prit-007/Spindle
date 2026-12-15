import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'mornye_runtime_adapter.dart';

/// Thrown when the native engine cannot be created, loaded, or invoked.
final class MornyeEngineException implements Exception {
  MornyeEngineException(this.message);
  final String message;
  @override
  String toString() => 'MornyeEngineException: $message';
}

/// Native function type signatures mirrored from `rust/mornye_js/src/capi.rs`.
///
/// Every exported symbol is a plain C function taking NUL-terminated UTF-8
/// strings (modeled as `Pointer<Uint8>`) and returning owned pointers or
/// primitives.
typedef _AbiVersion = int Function();
typedef _Create = Pointer<Void> Function(Pointer<Uint8>);
typedef _Load = Pointer<Uint8> Function(Pointer<Void>, Pointer<Uint8>);
typedef _Invoke = Pointer<Uint8> Function(
  Pointer<Void>,
  Pointer<Uint8>,
  Pointer<Uint8>,
);
typedef _HasExtension = int Function(Pointer<Void>);
typedef _SetCancelled = void Function(Pointer<Void>, int);
typedef _Logs = Pointer<Uint8> Function(Pointer<Void>);
typedef _FreeString = void Function(Pointer<Uint8>);
typedef _Destroy = void Function(Pointer<Void>);

/// libc `malloc`/`free` obtained via [`DynamicLibrary.process`], used to
/// allocate NUL-terminated UTF-8 buffers passed to the C ABI.
final class _Libc {
  _Libc._();

  static final DynamicLibrary _lib = DynamicLibrary.process();
  static final Pointer<Void> Function(int size) _malloc = _lib
      .lookupFunction<
        Pointer<Void> Function(Uint64),
        Pointer<Void> Function(int)
      >('malloc');
  static final void Function(Pointer<Void>) _free = _lib
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('free');

  /// Allocates [size] bytes. Returns a [`Pointer<Void>`] or null on failure.
  static Pointer<Void> malloc(int size) => _malloc(size);

  /// Frees [ptr].
  static void free(Pointer<Void> ptr) => _free(ptr);
}

/// Allocates a NUL-terminated UTF-8 buffer for [s].
///
/// Caller must free with [`_freeMyUtf8`].
Pointer<Uint8> _toNativeUtf8(String s) {
  final bytes = utf8.encoder.convert(s);
  final ptr = _Libc.malloc(bytes.length + 1).cast<Uint8>();
  if (ptr.address == 0) {
    throw MornyeEngineException('failed to allocate native string buffer');
  }
  final list = ptr.asTypedList(bytes.length + 1);
  for (var i = 0; i < bytes.length; i++) {
    list[i] = bytes[i];
  }
  list[bytes.length] = 0;
  return ptr;
}

/// One engine instance living on the background isolate.
///
/// Owns the [`DynamicLibrary`] handle, the resolved function pointers, and the
/// opaque `MornyeHandle` returned by `mornye_js_create`. All native calls are
/// made on this isolate only (the QuickJS runtime is thread-bound).
final class _NativeEngine {
  _NativeEngine(this._library);

  final DynamicLibrary _library;
  Pointer<Void>? _handle;

  late final _AbiVersion _abiVersion;
  late final _Create _create;
  late final _Load _load;
  late final _Invoke _invoke;
  late final _HasExtension _hasExtension;
  late final _SetCancelled _setCancelled;
  late final _Logs _logs;
  late final _FreeString _freeString;
  late final _Destroy _destroy;

  void _bind() {
    _abiVersion = _library.lookupFunction<Int32 Function(), int Function()>(
      'mornye_js_abi_version',
    );
    _create = _library
        .lookupFunction<
          Pointer<Void> Function(Pointer<Uint8>),
          Pointer<Void> Function(Pointer<Uint8>)
        >('mornye_js_create');
    _load = _library
        .lookupFunction<
          Pointer<Uint8> Function(Pointer<Void>, Pointer<Uint8>),
          Pointer<Uint8> Function(Pointer<Void>, Pointer<Uint8>)
        >('mornye_js_load');
    _invoke = _library
        .lookupFunction<
          Pointer<Uint8> Function(
            Pointer<Void>,
            Pointer<Uint8>,
            Pointer<Uint8>,
          ),
          Pointer<Uint8> Function(Pointer<Void>, Pointer<Uint8>, Pointer<Uint8>)
        >('mornye_js_invoke');
    _hasExtension = _library
        .lookupFunction<
          Int8 Function(Pointer<Void>),
          int Function(Pointer<Void>)
        >('mornye_js_has_extension');
    _setCancelled = _library
        .lookupFunction<
          Void Function(Pointer<Void>, Int8),
          void Function(Pointer<Void>, int)
        >('mornye_js_set_cancelled');
    _logs = _library
        .lookupFunction<
          Pointer<Uint8> Function(Pointer<Void>),
          Pointer<Uint8> Function(Pointer<Void>)
        >('mornye_js_logs');
    _freeString = _library
        .lookupFunction<
          Void Function(Pointer<Uint8>),
          void Function(Pointer<Uint8>)
        >('mornye_js_free_string');
    _destroy = _library
        .lookupFunction<
          Void Function(Pointer<Void>),
          void Function(Pointer<Void>)
        >('mornye_js_destroy');
  }

  /// ABI version the Dart bindings were compiled against.
  int abiVersion() => _abiVersion();

  /// Creates the engine restricted to [allowedDomainsJson] (a JSON string
  /// array). Returns `true` on success.
  bool create(String allowedDomainsJson) {
    if (_handle != null) return false;
    final ptr = _toNativeUtf8(allowedDomainsJson);
    final handle = _create(ptr);
    _freeMyUtf8(ptr);
    _handle = handle;
    return handle.address != 0;
  }

  /// Frees a NUL-terminated UTF-8 buffer allocated by the caller
  /// (via [`_toNativeUtf8`]) with libc `free`.
  void _freeMyUtf8(Pointer<Uint8> ptr) => _Libc.free(ptr.cast<Void>());

  /// Reads a NUL-terminated UTF-8 string from [ptr] returned by the engine
  /// and frees it with the engine's [`mornye_js_free_string`].
  String _readEngineString(Pointer<Uint8> ptr) {
    if (ptr.address == 0) return '';
    const maxScan = 1 << 20;
    final scan = ptr.asTypedList(maxScan);
    var len = 0;
    while (len < maxScan && scan[len] != 0) {
      len++;
    }
    final result = utf8.decoder.convert(scan.sublist(0, len));
    _freeString(ptr);
    return result;
  }

  bool get hasHandle => _handle != null && _handle!.address != 0;

  /// Loads [script]. Returns `null` on success or an error message.
  String? load(String script) {
    if (!hasHandle) return 'engine not created';
    final ptr = _toNativeUtf8(script);
    final result = _load(_handle!, ptr);
    _freeMyUtf8(ptr);
    if (result.address == 0) return null;
    return _readEngineString(result);
  }

  /// Invokes [hook] with [argsJson] (a JSON array). Returns the decoded JSON
  /// result, or `null` when the hook is missing (engine reports no hook /
  /// no extension). Throws [MornyeEngineException] on other errors.
  Object? invoke(String hook, String argsJson) {
    if (!hasHandle) throw MornyeEngineException('engine not created');
    final hookPtr = _toNativeUtf8(hook);
    final argsPtr = _toNativeUtf8(argsJson);
    final result = _invoke(_handle!, hookPtr, argsPtr);
    _freeMyUtf8(hookPtr);
    _freeMyUtf8(argsPtr);
    if (result.address == 0) {
      // Treat an empty/nil return as "no data" rather than an error.
      return null;
    }
    final json = _readEngineString(result);
    return _decodeJson(json);
  }

  bool hasExtension() {
    if (!hasHandle) return false;
    return _hasExtension(_handle!) != 0;
  }

  void setCancelled(bool cancelled) {
    if (!hasHandle) return;
    _setCancelled(_handle!, cancelled ? 1 : 0);
  }

  /// Captured host logs as a JSON array of `{level, message}` objects.
  String logs() {
    if (!hasHandle) return '[]';
    return _readEngineString(_logs(_handle!));
  }

  void dispose() {
    if (_handle != null && _handle!.address != 0) {
      _destroy(_handle!);
    }
    _handle = null;
  }
}

/// Decodes a JSON payload returned by the engine.
///
/// Engine results are already JSON (e.g. `"42"`, `true`, `[...]`, `{...}`).
/// Error envelopes use `__engine_error` / `__ffi_error` keys.
Object? _decodeJson(String json) {
  if (json.isEmpty) return null;
  final value = jsonDecode(json);
  if (value is Map) {
    final error = value['__engine_error'] ?? value['__ffi_error'];
    if (error is String && error.isNotEmpty) {
      throw MornyeEngineException(error);
    }
    return value;
  }
  return value;
}

/// Isolate entrypoint: owns one long-lived QuickJS engine on this thread.
///
/// [message] is a `(SendPort, String?)` tuple: the command `SendPort` to
/// reply to, plus an optional absolute path to the `mornye_js` shared library
/// (defaults to `MORNYE_JS_LIB` env, then platform fallbacks).
///
/// Command protocol — every message is a sendable `Map`:
///   {'op': 'load',           'id': int, 'script': String,
///                           'allowedDomainsJson': String}
///   {'op': 'invoke',         'id': int, 'hook': String, 'args': String}
///   {'op': 'has_extension',  'id': int}
///   {'op': 'set_cancelled',  'id': int, 'cancelled': bool}
///   {'op': 'logs',           'id': int}
///   {'op': 'dispose',        'id': int}
///
/// Replies are `{'id': int, 'value': ...}` or `{'id': int, 'error': String}`.
/// A fatal startup failure is surfaced by the isolate never completing the
/// handshake (the caller times out).
void _engineIsolate((SendPort, String?) message) {
  final (commandPort, bootstrap) = message;
  final engine = _NativeEngine(_openLibrary(bootstrap));
  engine._bind();

  final responsePort = ReceivePort();
  commandPort.send(responsePort.sendPort); // handshake

  responsePort.listen((incoming) {
    if (incoming is! Map || incoming['id'] == null) {
      return;
    }
    final id = incoming['id'] as int;
    final op = incoming['op'] as String?;
    try {
      switch (op) {
        case 'load':
          final created = engine.create(
            incoming['allowedDomainsJson'] as String? ?? '[]',
          );
          if (!created) {
            commandPort.send({'id': id, 'error': 'engine already created'});
            break;
          }
          final error = engine.load(incoming['script'] as String? ?? '');
          commandPort.send({'id': id, 'value': error == null});
        case 'invoke':
          final result = engine.invoke(
            incoming['hook'] as String? ?? '',
            incoming['args'] as String? ?? '[]',
          );
          commandPort.send({'id': id, 'value': result});
        case 'has_extension':
          commandPort.send({'id': id, 'value': engine.hasExtension()});
        case 'set_cancelled':
          engine.setCancelled(incoming['cancelled'] as bool? ?? false);
          commandPort.send({'id': id, 'value': true});
        case 'logs':
          commandPort.send({'id': id, 'value': engine.logs()});
        case 'dispose':
          engine.dispose();
          commandPort.send({'id': id, 'value': true});
          responsePort.close();
        default:
          commandPort.send({'id': id, 'error': 'unknown op: $op'});
      }
    } on MornyeEngineException catch (e) {
      commandPort.send({'id': id, 'error': e.message});
    } catch (e, stack) {
      commandPort.send({'id': id, 'error': '$e\n$stack'});
    }
  });
}

/// Resolves the `mornye_js` shared library for the current platform.
///
/// Resolution order:
///   1. [bootstrap] / `MORNYE_JS_LIB` environment variable (explicit path).
///   2. Platform-default basename (`libmornye_js.so`, `.dylib`, `.dll`).
///
/// Returns a [`DynamicLibrary`] or throws [MornyeEngineException].
DynamicLibrary _openLibrary(String? bootstrap) {
  final explicit = bootstrap ?? Platform.environment['MORNYE_JS_LIB'];
  if (explicit != null && explicit.isNotEmpty) {
    final file = File(explicit);
    if (file.existsSync()) {
      return DynamicLibrary.open(explicit);
    }
    throw MornyeEngineException('mornye_js library not found at $explicit');
  }
  final basename = switch (Platform.operatingSystem) {
    'android' || 'linux' => 'libmornye_js.so',
    'macos' || 'ios' => 'libmornye_js.dylib',
    'windows' => 'mornye_js.dll',
    _ => throw MornyeEngineException(
      'unsupported platform for mornye_js: ${Platform.operatingSystem}',
    ),
  };
  try {
    return DynamicLibrary.open(basename);
  } catch (e) {
    throw MornyeEngineException('could not load $basename: $e');
  }
}

/// `MornyeJsEngine` backed by the Rust `mornye_js` C ABI on a background
/// isolate.
///
/// A single long-lived engine is created when [`load`] is first invoked and
/// reused for every subsequent hook call. The isolate is torn down on
/// [`dispose`].
final class MornyeFfiEngine implements MornyeJsEngine {
  MornyeFfiEngine({this.libraryPath});

  /// Explicit path to the `mornye_js` shared library (used in tests/dev).
  /// When `null`, resolution falls back to `MORNYE_JS_LIB` and platform
  /// defaults.
  final String? libraryPath;

  ReceivePort? _responses;
  Isolate? _isolate;
  SendPort? _commands;
  final _pending = <int, Completer<Object?>>{};
  int _nextId = 0;
  bool _disposed = false;
  bool _started = false;
  Future<void>? _start;
  String? _fatal;

  /// Whether the engine has been created and a script loaded.
  bool get isLoaded => _started;

  @override
  Future<void> load(String source, MornyeHostServices host) async {
    if (_disposed) {
      throw MornyeEngineException('engine disposed');
    }
    await _ensureStarted();
    final allowedDomains = host.httpBridge.allowedDomains.join(',');
    final domainsJson = allowedDomains.isEmpty ? '[]' : '[$allowedDomains]';
    final ok = await _command({
      'op': 'load',
      'script': source,
      'allowedDomainsJson': domainsJson,
    });
    if (ok is bool && ok == false) {
      throw MornyeEngineException('failed to load extension');
    }
    _started = true;
  }

  @override
  Future<Object?> invoke(String hook, List<Object?> args) async {
    if (_disposed) {
      throw MornyeEngineException('engine disposed');
    }
    await _ensureStarted();
    final argsJson = jsonEncode(args);
    try {
      return await _command({'op': 'invoke', 'hook': hook, 'args': argsJson});
    } on MornyeEngineException catch (e) {
      // Missing hook (engine reports "extension has no hook" or "no extension
      // registered") -> null so the adapter can try the next candidate hook
      // in `_invokeAny`.
      if (e.message.contains('has no hook') ||
          e.message.contains('no extension registered')) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final commands = _commands;
    if (commands != null) {
      try {
        await _sendRaw({'op': 'dispose'})
            .timeout(const Duration(seconds: 5), onTimeout: () => null);
      } catch (error) {
        // Teardown is best-effort: the isolate is killed below regardless,
        // but the failure is still visible in the attached observatory.
        developer.log(
          'engine dispose handshake failed: $error',
          name: 'mornye_ffi_engine',
          level: 500, // DEBUG
        );
      }
    }
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _responses?.close();
    _responses = null;
    for (final completer in _pending.values) {
      if (!completer.isCompleted) {
        completer.completeError(MornyeEngineException('engine disposed'));
      }
    }
    _pending.clear();
    _commands = null;
    _started = false;
  }

  /// Ensures the background isolate is running and the command channel open.
  Future<void> _ensureStarted() async {
    if (_disposed) {
      throw MornyeEngineException('engine disposed');
    }
    if (_commands != null) return;
    _start ??= _spawnIsolate();
    await _start!;
    if (_fatal != null) {
      final fatal = _fatal!;
      _fatal = null;
      throw MornyeEngineException('engine isolate failed: $fatal');
    }
    if (_commands == null) {
      throw MornyeEngineException('engine isolate did not start');
    }
  }

  Future<void> _spawnIsolate() async {
    final responsePort = ReceivePort();

    _isolate = await Isolate.spawn(_engineIsolate, (
      responsePort.sendPort,
      libraryPath,
    ), errorsAreFatal: true);

    // A `ReceivePort` is a single-subscription stream, so it can only be
    // listened to once. The handshake and the command replies therefore share
    // a single subscription: the first `SendPort` message completes the
    // handshake, every later message is routed to its pending completer.
    final handshake = Completer<SendPort>();
    _responses = responsePort;
    final subscription = responsePort.listen((message) {
      if (message is SendPort && !handshake.isCompleted) {
        handshake.complete(message);
        return;
      }
      _handleResponse(message);
    });

    try {
      final commands = await handshake.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          _isolate?.kill(priority: Isolate.immediate);
          throw MornyeEngineException('engine isolate handshake timed out');
        },
      );
      _commands = commands;
    } catch (_) {
      await subscription.cancel();
      _responses = null;
      rethrow;
    }
  }

  void _handleResponse(Object? message) {
    if (message is! Map) return;
    final id = message['id'];
    if (id is! int) return;
    final completer = _pending.remove(id);
    if (completer == null) return;
    if (message.containsKey('error')) {
      completer.completeError(MornyeEngineException(message['error']));
    } else {
      completer.complete(message['value']);
    }
  }

  /// Sends a command and waits for its reply.
  Future<Object?> _command(Map<String, Object?> message) {
    final id = _nextId++;
    final completer = Completer<Object?>();
    _pending[id] = completer;
    final command = Map<String, Object?>.from(message)..['id'] = id;
    _sendRaw(command).catchError((e) {
      _pending.remove(id);
      completer.completeError(e);
    });
    return completer.future;
  }

  Future<void> _sendRaw(Map<String, Object?> command) {
    final commands = _commands;
    if (commands == null) {
      return Future.error(MornyeEngineException('engine not started'));
    }
    commands.send(command);
    return Future.value(null);
  }
}
