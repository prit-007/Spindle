import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;

import 'rust_indexer_ffi.dart';

/// Deduplicated on-disk thumbnail cache for embedded/local artwork.
///
/// Files are named by content hash so multiple tracks sharing identical cover
/// bytes map to one 256x256 JPEG.
///
/// When a [ThumbnailBackend] (typically the native Rust [RustIndexerFfi]) is
/// supplied, hashing and resizing are delegated to it; the pure-Dart `image`
/// decoder remains as the fallback so thumbnails still work without the
/// native library.
final class ThumbnailCache {
  ThumbnailCache(this.directory, {this.native});

  final Directory directory;
  final ThumbnailBackend? native;

  /// Returns a cached thumbnail URI for [bytes], creating a 256x256 JPEG when
  /// missing. Returns null when bytes cannot be decoded.
  Future<Uri?> putIfAbsent(Uint8List bytes) async {
    if (bytes.isEmpty) return null;
    await directory.create(recursive: true);
    final digest = _digest(bytes);
    if (digest == null) return null;
    final file = File('${directory.path}${Platform.pathSeparator}$digest.jpg');
    if (await file.exists()) {
      return file.uri;
    }

    // Native path (Rust hasher + resizer): the backend writes the file using
    // the same `${digest}.jpg` naming scheme, so the dedup key stays stable.
    final nativePath = _generateNative(bytes);
    if (nativePath != null) {
      final generated = File(nativePath);
      if (await generated.exists()) {
        return generated.uri;
      }
    }

    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final square = img.copyResizeCropSquare(decoded, size: 256);
    final jpg = Uint8List.fromList(img.encodeJpg(square, quality: 82));
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(jpg, flush: true);
    await tmp.rename(file.path);
    return file.uri;
  }

  /// Effective thumbnail edge size: the native spec when available, the
  /// Dart fallback default otherwise.
  int get thumbnailSize => native?.thumbnailSize ?? 256;

  /// Effective JPEG quality: the native spec when available, the Dart
  /// fallback default otherwise.
  int get thumbnailQuality => native?.thumbnailQuality ?? 82;

  String? _digest(Uint8List bytes) {
    final native = this.native;
    if (native != null) {
      try {
        final hash = native.computeCoverHash(bytes);
        if (hash != null && hash.isNotEmpty) return hash;
      } on Object {
        // Fall through to the Dart hasher.
      }
    }
    try {
      return sha256.convert(bytes).toString();
    } on Object {
      return null;
    }
  }

  String? _generateNative(Uint8List bytes) {
    final native = this.native;
    if (native == null) return null;
    try {
      return native.generateThumbnail(bytes, directory.path);
    } on Object {
      return null;
    }
  }
}
