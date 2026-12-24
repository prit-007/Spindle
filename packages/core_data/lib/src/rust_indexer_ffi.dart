import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:core_domain/core_domain.dart';

/// Pluggable thumbnail generation backend.
///
/// [RustIndexerFfi] adapts the native Rust cover hasher/resizer; callers can
/// supply their own implementation in tests. Every method reports failure by
/// returning null (or throwing, which callers treat as failure) so the
/// pure-Dart fallback in `ThumbnailCache` can take over.
abstract interface class ThumbnailBackend {
  /// Content digest for [coverArt] used as the dedup file name, or null when
  /// the bytes cannot be hashed.
  String? computeCoverHash(Uint8List coverArt);

  /// Writes a square JPEG thumbnail for [coverArt] into [thumbDir] and
  /// returns its absolute path, or null when the bytes cannot be decoded.
  String? generateThumbnail(Uint8List coverArt, String thumbDir);

  /// Thumbnail edge size in pixels.
  int get thumbnailSize;

  /// JPEG encoder quality (0–100).
  int get thumbnailQuality;
}

/// Opaque handle to the loaded `audio_indexer` native library.
///
/// On Android/iOS/Linux/macOS the library is `libaudio_indexer.<ext>`;
/// on Windows it is `audio_indexer.dll`.
final class RustIndexerLibrary {
  RustIndexerLibrary(this._lib);

  /// The underlying native library handle.
  final DynamicLibrary _lib;

  /// Load the native library from [libraryPath], or from the platform's
  /// standard bundle locations when [libraryPath] is omitted.
  ///
  /// Returns null (instead of throwing) when the library cannot be found or
  /// loaded, so callers can fall back to the pure-Dart scanner.
  static RustIndexerLibrary? load({String? libraryPath}) {
    if (libraryPath != null) {
      try {
        return RustIndexerLibrary(DynamicLibrary.open(libraryPath));
      } on Object {
        return null;
      }
    }

    for (final candidate in _platformCandidates()) {
      try {
        return RustIndexerLibrary(DynamicLibrary.open(candidate));
      } on Object {
        // Try next candidate.
      }
    }

    // Last resort: the library is already loaded into the process (this is
    // how bundled Android/iOS libraries are linked).
    try {
      return RustIndexerLibrary(DynamicLibrary.process());
    } on Object {
      return null;
    }
  }

  static List<String> _platformCandidates() {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final sep = Platform.pathSeparator;
    if (Platform.isIOS || Platform.isMacOS) {
      return ['libaudio_indexer.dylib', '$exeDir${sep}libaudio_indexer.dylib'];
    }
    if (Platform.isWindows) {
      return ['audio_indexer.dll', '$exeDir${sep}audio_indexer.dll'];
    }
    // Android (bundled in jniLibs) and Linux.
    return ['libaudio_indexer.so', '$exeDir${sep}libaudio_indexer.so'];
  }
}

/// High-level FFI bindings for the `audio_indexer` native library.
///
/// All methods allocate and free native memory automatically.
/// Methods are synchronous; callers should use `Isolate.run` or `compute`
/// to avoid blocking the UI thread.
final class RustIndexerFfi implements ThumbnailBackend {
  RustIndexerFfi(this.library);

  final RustIndexerLibrary library;

  DynamicLibrary get _library => library._lib;

  // libc allocators for preparing C string arguments
  late final Pointer<Void> Function(int) _malloc;
  late final void Function(Pointer<Void>) _free;
  late final void Function(Pointer<Int8>) _freeString;

  // audio_indexer functions
  late final Pointer<Int8> Function(Pointer<Int8>, int, Pointer<Int8>, int)
  _indexFile;
  late final Pointer<Int8> Function(Pointer<Uint8>, int) _computeCoverHash;
  late final Pointer<Int8> Function(Pointer<Uint8>, int, Pointer<Int8>, int)
  _generateThumbnail;
  late final Pointer<Int8> Function() _supportedExtensions;
  late final Pointer<Int8> Function() _thumbnailSize;
  late final Pointer<Int8> Function() _thumbnailQuality;

  /// Bind all native function pointers. Must be called before any other method.
  void bind() {
    _malloc = _library
        .lookupFunction<
          Pointer<Void> Function(Uint64),
          Pointer<Void> Function(int)
        >('malloc');
    _free = _library
        .lookupFunction<
          Void Function(Pointer<Void>),
          void Function(Pointer<Void>)
        >('free');
    _freeString = _library
        .lookupFunction<
          Void Function(Pointer<Int8>),
          void Function(Pointer<Int8>)
        >('audio_indexer_free_string');
    _indexFile = _library
        .lookupFunction<
          Pointer<Int8> Function(Pointer<Int8>, Int, Pointer<Int8>, Int),
          Pointer<Int8> Function(Pointer<Int8>, int, Pointer<Int8>, int)
        >('audio_indexer_index_file');
    _computeCoverHash = _library
        .lookupFunction<
          Pointer<Int8> Function(Pointer<Uint8>, Int),
          Pointer<Int8> Function(Pointer<Uint8>, int)
        >('audio_indexer_compute_cover_hash');
    _generateThumbnail = _library
        .lookupFunction<
          Pointer<Int8> Function(Pointer<Uint8>, Int, Pointer<Int8>, Int),
          Pointer<Int8> Function(Pointer<Uint8>, int, Pointer<Int8>, int)
        >('audio_indexer_generate_thumbnail');
    _supportedExtensions = _library
        .lookupFunction<Pointer<Int8> Function(), Pointer<Int8> Function()>(
          'audio_indexer_supported_extensions',
        );
    _thumbnailSize = _library
        .lookupFunction<Pointer<Int8> Function(), Pointer<Int8> Function()>(
          'audio_indexer_thumbnail_size',
        );
    _thumbnailQuality = _library
        .lookupFunction<Pointer<Int8> Function(), Pointer<Int8> Function()>(
          'audio_indexer_thumbnail_quality',
        );
  }

  /// Index a single audio file at [path], generating a 256×256 JPEG thumbnail
  /// in [thumbDir] when cover art is present.
  ///
  /// Returns a [Track] with `thumbnailUri` populated, or throws a
  /// [RustIndexerException] on error.
  Track indexFile(String path, {String? thumbDir}) {
    final pathPtr = _allocateUtf8(path);
    final thumbPtr = thumbDir != null ? _allocateUtf8(thumbDir) : nullptr;

    try {
      final resultPtr = _indexFile(
        pathPtr.cast<Int8>(),
        path.length,
        thumbPtr.cast<Int8>(),
        thumbDir != null ? thumbDir.length : 0,
      );

      final json = _cStringToDart(resultPtr.cast<Int8>());
      final parsed = _parseFfiJson(json);

      if (parsed.isError) {
        throw RustIndexerException(
          parsed.err!['code'] as String?,
          parsed.err!['message'] as String?,
        );
      }

      return _trackFromJson(parsed.ok!);
    } finally {
      _freeString(pathPtr.cast<Int8>());
      if (thumbPtr.address != 0) {
        _freeString(thumbPtr.cast<Int8>());
      }
    }
  }

  /// Compute the SHA-256 hex digest of [coverArt] bytes.
  ///
  /// Returns the hash string, or null when hashing fails.
  @override
  String? computeCoverHash(Uint8List coverArt) {
    final bytesPtr = _allocateBytes(coverArt);
    try {
      final resultPtr = _computeCoverHash(bytesPtr, coverArt.length);

      final json = _cStringToDart(resultPtr.cast<Int8>());
      final parsed = _parseFfiJson(json);

      if (parsed.isError) {
        return null;
      }

      return parsed.ok!['hash'] as String;
    } on Object {
      return null;
    } finally {
      _free(bytesPtr.cast<Void>());
    }
  }

  /// Generate a 256×256 JPEG thumbnail from [coverArt] bytes in [thumbDir].
  ///
  /// Returns the absolute path to the generated thumbnail, or null on error.
  @override
  String? generateThumbnail(Uint8List coverArt, String thumbDir) {
    final bytesPtr = _allocateBytes(coverArt);
    final thumbPtr = _allocateUtf8(thumbDir);

    try {
      final resultPtr = _generateThumbnail(
        bytesPtr,
        coverArt.length,
        thumbPtr,
        thumbDir.length,
      );

      final json = _cStringToDart(resultPtr.cast<Int8>());
      final parsed = _parseFfiJson(json);

      if (parsed.isError) {
        return null;
      }

      return parsed.ok!['thumbnail_path'] as String;
    } on Object {
      return null;
    } finally {
      _free(bytesPtr.cast<Void>());
      _freeString(thumbPtr.cast<Int8>());
    }
  }

  /// Return the list of supported audio file extensions.
  List<String> supportedExtensions() {
    final resultPtr = _supportedExtensions();

    final json = _cStringToDart(resultPtr.cast<Int8>());
    final parsed = _parseFfiJson(json);

    if (parsed.isError) {
      throw RustIndexerException(
        parsed.err!['code'] as String?,
        parsed.err!['message'] as String?,
      );
    }

    final exts = parsed.ok!['extensions'] as List<dynamic>;
    return exts.cast<String>();
  }

  /// The thumbnail output size in pixels (256 default when the FFI call fails).
  @override
  int get thumbnailSize {
    try {
      final resultPtr = _thumbnailSize();

      final json = _cStringToDart(resultPtr.cast<Int8>());
      final parsed = _parseFfiJson(json);

      if (parsed.isError) {
        return 256;
      }

      return parsed.ok!['size'] as int;
    } on Object {
      return 256;
    }
  }

  /// The JPEG quality used for thumbnails (82 default when the FFI call fails).
  @override
  int get thumbnailQuality {
    try {
      final resultPtr = _thumbnailQuality();

      final json = _cStringToDart(resultPtr.cast<Int8>());
      final parsed = _parseFfiJson(json);

      if (parsed.isError) {
        return 82;
      }

      return parsed.ok!['quality'] as int;
    } on Object {
      return 82;
    }
  }

  /// Allocate a NUL-terminated UTF-8 buffer in native memory for [s].
  ///
  /// The caller must free the returned pointer with [_freeString].
  Pointer<Int8> _allocateUtf8(String s) {
    final bytes = utf8.encoder.convert(s);
    final nativePtr = _malloc(bytes.length + 1).cast<Uint8>();
    if (nativePtr.address == 0) {
      throw OutOfMemoryError();
    }

    final list8 = nativePtr.asTypedList(bytes.length + 1);
    for (var i = 0; i < bytes.length; i++) {
      list8[i] = bytes[i];
    }
    list8[bytes.length] = 0;

    return nativePtr.cast<Int8>();
  }

  /// Allocate a native buffer and copy [bytes] into it.
  ///
  /// The caller must free the returned pointer with [_free].
  Pointer<Uint8> _allocateBytes(List<int> bytes) {
    final nativePtr = _malloc(bytes.length).cast<Uint8>();
    if (nativePtr.address == 0) {
      throw OutOfMemoryError();
    }

    final list8 = nativePtr.asTypedList(bytes.length);
    for (var i = 0; i < bytes.length; i++) {
      list8[i] = bytes[i];
    }

    return nativePtr;
  }

  /// Convert a C string pointer to a Dart [String], freeing it with [_freeString].
  String _cStringToDart(Pointer<Int8> ptr) {
    if (ptr.address == 0) {
      return '';
    }
    try {
      final bytes = <int>[];
      var i = 0;
      while (ptr[i] != 0) {
        bytes.add(ptr[i]);
        i++;
      }
      return utf8.decode(bytes);
    } finally {
      _freeString(ptr);
    }
  }
}

/// Parsed JSON result from an FFI call.
final class _FfiResult {
  _FfiResult(this.ok, this.err);

  final Map<String, dynamic>? ok;
  final Map<String, dynamic>? err;

  bool get isOk => ok != null;
  bool get isError => err != null;
}

/// Parse a JSON string returned by an FFI function into [_FfiResult].
_FfiResult _parseFfiJson(String json) {
  final decoded = jsonDecode(json) as Map<String, dynamic>;
  if (decoded.containsKey('ok')) {
    return _FfiResult(decoded['ok'] as Map<String, dynamic>, null);
  }
  if (decoded.containsKey('err')) {
    return _FfiResult(null, decoded['err'] as Map<String, dynamic>);
  }
  return _FfiResult(null, {
    'code': 'unknown_format',
    'message': 'unexpected FFI response format',
  });
}

/// Convert a JSON object from FFI into a domain [Track].
Track _trackFromJson(Map<String, dynamic> json) {
  return Track(
    id: json['path'] as String,
    sourceId: 'local',
    title: json['title'] as String,
    artist: json['artist'] as String,
    album: json['album'] as String?,
    composer: json['composer'] as String?,
    genre: json['genre'] as String?,
    year: (json['year'] as num?)?.toInt(),
    trackNumber: (json['track_number'] as num?)?.toInt(),
    discNumber: (json['disc_number'] as num?)?.toInt(),
    bitrate: (json['bitrate_kbps'] as num?)?.toInt(),
    sampleRate: (json['sample_rate'] as num?)?.toInt(),
    duration: Duration(milliseconds: (json['duration_ms'] as num).toInt()),
    format: json['format'] as String?,
    uri: Uri.file(json['path'] as String),
    thumbnailUri: (json['thumbnail_path'] as String?) != null
        ? Uri.file(json['thumbnail_path'] as String)
        : null,
    dominantColor: (json['dominant_color'] as num?)?.toInt(),
    waveformPeaks: (json['waveform_peaks'] as List<dynamic>?)
        ?.map((e) => (e as num).toInt() / 255.0)
        .toList(),
    isExplicit: false,
    isLiveStream: false,
  );
}

/// Thrown when the native `audio_indexer` library returns an error.
final class RustIndexerException implements Exception {
  RustIndexerException(this.code, this.message);

  final String? code;
  final String? message;

  @override
  String toString() => 'RustIndexerException($code: $message)';
}
