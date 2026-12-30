import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/widgets/studio_skeleton.dart';

/// Renders a track's artwork poster from `file://` or `http`/`https` URIs,
/// falling back to a Walkman-styled placeholder icon when absent or unreadable.
class TrackArtwork extends StatelessWidget {
  const TrackArtwork({
    required this.uri,
    this.thumbnailUri,
    this.size = 44,
    this.borderRadius = 8,
    this.icon = FLucideIcons.music,
    this.active = false,
    this.colorSeed,
    this.heroTag,
    super.key,
  });

  final Uri? uri;
  final Uri? thumbnailUri;
  final double size;
  final double borderRadius;
  final IconData icon;
  final bool active;
  final String? colorSeed;
  final String? heroTag;

  /// Pre-decodes [uri] into the Flutter image cache at a DPR-clamped
  /// [ResizeImage] resolution so track transitions do not hitch on frame 1.
  static Future<void> precache(
    BuildContext context,
    Uri? uri, {
    double size = 280,
  }) async {
    if (uri == null) return;
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final decodePx = (size * dpr).round().clamp(48, 512);
    ImageProvider? base;
    if (uri.scheme == 'http' || uri.scheme == 'https') {
      base = NetworkImage(uri.toString());
    } else if (uri.scheme == 'file') {
      base = FileImage(File.fromUri(uri));
    }
    if (base == null) return;
    try {
      await precacheImage(
        ResizeImage(base, width: decodePx, height: decodePx),
        context,
      );
    } on Object {
      // Ignore transient network or file decode errors during speculative prefetch.
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final seedHue = colorSeed == null
        ? null
        : (colorSeed!.hashCode.abs() % 360).toDouble();
    Widget fallback() => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: seedHue == null ? colors.muted : null,
        gradient: seedHue == null
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  HSLColor.fromAHSL(1, seedHue, 0.35, 0.24).toColor(),
                  HSLColor.fromAHSL(
                    1,
                    (seedHue + 36) % 360,
                    0.40,
                    0.16,
                  ).toColor(),
                ],
              ),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: active ? colors.primary : colors.border),
      ),
      child: Icon(
        icon,
        size: size * 0.45,
        color: active ? colors.primary : colors.mutedForeground,
      ),
    );

    final dpr = MediaQuery.devicePixelRatioOf(context);
    // DPR-clamped decode: keeps small list/mini-player art from decoding as
    // full embedded covers (e.g. 540x540 -> ~168x168 on 3x for 56dp).
    final decodePx = (size * dpr).round().clamp(48, 384);
    final filterQuality = size <= 128
        ? FilterQuality.low
        : FilterQuality.medium;

    final isSmallSurface = size <= 160;
    // Prefer pre-scaled thumbnail on small surfaces; full-res on large/hero.
    final resolved = isSmallSurface
        ? (thumbnailUri ?? uri)
        : (uri ?? thumbnailUri);
    final fullRes = uri;
    Widget child;
    if (resolved != null &&
        (resolved.scheme == 'http' || resolved.scheme == 'https')) {
      child = ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.network(
          resolved.toString(),
          width: size,
          height: size,
          cacheWidth: decodePx,
          cacheHeight: decodePx,
          filterQuality: filterQuality,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            if (wasSynchronouslyLoaded || frame != null) {
              return AnimatedOpacity(
                opacity: 1.0,
                duration: const Duration(milliseconds: 180),
                child: child,
              );
            }
            return StudioShimmer(
              child: SkeletonBox(
                width: size,
                height: size,
                borderRadius: borderRadius,
              ),
            );
          },
          errorBuilder: (_, _, _) => fallback(),
        ),
      );
    } else if (resolved != null && resolved.scheme == 'file') {
      child = ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.file(
          File.fromUri(resolved),
          width: size,
          height: size,
          cacheWidth: decodePx,
          cacheHeight: decodePx,
          filterQuality: filterQuality,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          frameBuilder:
              (!isSmallSurface &&
                  thumbnailUri != null &&
                  fullRes != null &&
                  fullRes.scheme == 'file')
              ? (context, image, frame, wasSynchronouslyLoaded) {
                  if (wasSynchronouslyLoaded || frame != null) return image;
                  return Image.file(
                    File.fromUri(thumbnailUri!),
                    width: size,
                    height: size,
                    cacheWidth: 256,
                    cacheHeight: 256,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => fallback(),
                  );
                }
              : null,
          errorBuilder: (_, _, _) => fallback(),
        ),
      );
    } else {
      child = fallback();
    }

    final tag = heroTag;
    if (tag != null) {
      return Hero(
        tag: tag,
        flightShuttleBuilder:
            (_, animation, direction, fromHeroContext, toHeroContext) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(borderRadius),
                child: toHeroContext.widget,
              );
            },
        child: child,
      );
    }
    return child;
  }
}
