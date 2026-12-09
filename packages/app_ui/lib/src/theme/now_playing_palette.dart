import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Color resolution utilities for the Now Playing surface.
///
/// Clamps tint saturation (0.35–0.85) and lightness (0.25–0.45) so ambient
/// backdrops stay dark enough for foreground text, and picks black or white
/// on-accent foregrounds with at least 4.5:1 WCAG contrast.
abstract final class NowPlayingPalette {
  static Color resolveTint(Color rawColor) {
    final hsl = HSLColor.fromColor(rawColor);
    return hsl
        .withSaturation(hsl.saturation.clamp(0.35, 0.85))
        .withLightness(hsl.lightness.clamp(0.25, 0.45))
        .toColor();
  }

  static Color onAccentColor(Color accent) {
    final lum = accent.computeLuminance();
    final whiteContrast = 1.05 / (lum + 0.05);
    final blackContrast = (lum + 0.05) / 0.05;
    return blackContrast >= math.max(4.5, whiteContrast)
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);
  }
}
