import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Renders a track's artwork poster from `file://` or `http`/`https` URIs,
/// falling back to a Walkman-styled placeholder icon when absent or unreadable.
class TrackArtwork extends StatelessWidget {
  const TrackArtwork({
    required this.uri,
    this.size = 44,
    this.borderRadius = 8,
    this.icon = FLucideIcons.music,
    this.active = false,
    this.colorSeed,
    super.key,
  });

  final Uri? uri;
  final double size;
  final double borderRadius;
  final IconData icon;
  final bool active;
  final String? colorSeed;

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
                  HSLColor.fromAHSL(1, (seedHue + 36) % 360, 0.40, 0.16)
                      .toColor(),
                ],
              ),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: active ? colors.primary : colors.border,
        ),
      ),
      child: Icon(
        icon,
        size: size * 0.45,
        color: active ? colors.primary : colors.mutedForeground,
      ),
    );

    final decodePx = (size * 2).round().clamp(48, 512);
    final filterQuality = size <= 96 ? FilterQuality.low : FilterQuality.medium;

    final resolved = uri;
    if (resolved != null &&
        (resolved.scheme == 'http' || resolved.scheme == 'https')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.network(
          resolved.toString(),
          width: size,
          height: size,
          cacheWidth: decodePx,
          filterQuality: filterQuality,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback(),
        ),
      );
    }
    if (resolved != null && resolved.scheme == 'file') {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.file(
          File.fromUri(resolved),
          width: size,
          height: size,
          cacheWidth: decodePx,
          filterQuality: filterQuality,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback(),
        ),
      );
    }
    return fallback();
  }
}
