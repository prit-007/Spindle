import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;

/// Fallback accent used when artwork cannot be decoded or has no saturated
/// pixels worth tinting the UI with.
const Color artworkPaletteFallback = Color(0xFFF59E0B);

/// Decodes [path] and returns the most display-friendly dominant color as an
/// ARGB integer, or `null` when the file is unreadable or too desaturated.
///
/// Deliberately synchronous and UI-free so it can run on a background isolate
/// via [Isolate.run] (see [extractArtworkColor]).
int? dominantColorFromPath(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    return null;
  }
  final decoded = img.decodeImage(file.readAsBytesSync());
  if (decoded == null) {
    return null;
  }

  // A 16x16 sample is plenty for a dominant tint and keeps the scan cheap.
  final sample = img.copyResize(
    decoded,
    width: 16,
    height: 16,
    interpolation: img.Interpolation.average,
  );

  var bestScore = -1.0;
  int? bestColor;
  for (var y = 0; y < sample.height; y++) {
    for (var x = 0; x < sample.width; x++) {
      final pixel = sample.getPixel(x, y);
      final r = pixel.r / 255.0;
      final g = pixel.g / 255.0;
      final b = pixel.b / 255.0;
      final maxC = r > g ? (r > b ? r : b) : (g > b ? g : b);
      final minC = r < g ? (r < b ? r : b) : (g < b ? g : b);
      final lum = (maxC + minC) * 0.5;
      final delta = maxC - minC;
      final sat = delta < 0.001
          ? 0.0
          : delta / (1.0 - (2.0 * lum - 1.0).abs()).clamp(0.05, 1.0);
      final lumWeight = (1.0 - (lum - 0.5).abs() * 1.4).clamp(0.1, 1.0);
      final score = sat * lumWeight;
      if (score > bestScore) {
        bestScore = score;
        final color =
            (0xFF << 24) |
            (pixel.r.toInt() << 16) |
            (pixel.g.toInt() << 8) |
            pixel.b.toInt();
        bestColor = color;
      }
    }
  }

  return bestScore > 0.15 ? bestColor : null;
}

/// Decodes artwork on a background isolate so a 500x500 JPEG never blocks the
/// UI thread.
Future<int?> extractArtworkColor(String path) =>
    Isolate.run(() => dominantColorFromPath(path));

/// Caches dominant artwork colors keyed by artwork [Uri].
///
/// Cover art is shared by every track of an album, so keying by URI means one
/// decode per image instead of one per track. Concurrent requests for the same
/// image are coalesced.
final class ArtworkPalette {
  ArtworkPalette({Future<int?> Function(String path)? loader})
    : _loader = loader ?? extractArtworkColor;

  final Future<int?> Function(String path) _loader;
  final Map<Uri, Color?> _resolved = <Uri, Color?>{};
  final Set<Uri> _inFlight = <Uri>{};

  /// Cached color for [uri], or null when it is unresolved or has no tint.
  Color? cached(Uri uri) => _resolved[uri];

  /// Whether [uri] has finished decoding (even if it yielded no color).
  bool isResolved(Uri uri) => _resolved.containsKey(uri);

  /// Returns the cached color for [uri] immediately, starting a background
  /// decode the first time it is requested.
  ///
  /// [samplePath] is the on-disk image actually decoded; it defaults to
  /// [uri]'s file path. Colors stay keyed by [uri] so a canonical artwork URI
  /// (and its cached thumbnail) share one cache entry.
  ///
  /// [onResolved] is invoked with the decoded color (or null) so callers can
  /// refresh the UI without polling.
  Color? resolve(
    Uri uri, {
    String? samplePath,
    void Function(Color? color)? onResolved,
    void Function(Object error)? onError,
  }) {
    if (_resolved.containsKey(uri)) {
      return _resolved[uri];
    }
    if (!_inFlight.add(uri)) {
      return null;
    }
    unawaited(
      _load(
        uri,
        samplePath: samplePath,
        onResolved: onResolved,
        onError: onError,
      ),
    );
    return null;
  }

  Future<void> _load(
    Uri uri, {
    String? samplePath,
    void Function(Color? color)? onResolved,
    void Function(Object error)? onError,
  }) async {
    final path = samplePath ?? (uri.scheme == 'file' ? uri.toFilePath() : null);
    if (path == null) {
      _resolved[uri] = null;
      _inFlight.remove(uri);
      return;
    }
    try {
      final argb = await _loader(path);
      final color = argb == null ? null : Color(argb);
      _resolved[uri] = color;
      onResolved?.call(color);
    } on Object catch (error) {
      _resolved[uri] = null;
      onError?.call(error);
    } finally {
      _inFlight.remove(uri);
    }
  }
}
