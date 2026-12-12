import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;

/// Deduplicated on-disk thumbnail cache for embedded/local artwork.
///
/// Files are named by content hash so multiple tracks sharing identical cover
/// bytes map to one 256x256 JPEG.
final class ThumbnailCache {
  ThumbnailCache(this.directory);

  final Directory directory;

  /// Returns a cached thumbnail URI for [bytes], creating a 256x256 JPEG when
  /// missing. Returns null when bytes cannot be decoded.
  Future<Uri?> putIfAbsent(Uint8List bytes) async {
    if (bytes.isEmpty) return null;
    final digest = sha256.convert(bytes).toString();
    await directory.create(recursive: true);
    final file = File('${directory.path}${Platform.pathSeparator}$digest.jpg');
    if (await file.exists()) {
      return file.uri;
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
}
