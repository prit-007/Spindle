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

  /// WCAG 2.1 contrast ratio between [foreground] and [background].
  static double contrastRatio(Color foreground, Color background) {
    final fg = foreground.a < 1.0
        ? Color.alphaBlend(foreground, background)
        : foreground;
    final l1 = fg.computeLuminance();
    final l2 = background.computeLuminance();
    final lighter = math.max(l1, l2);
    final darker = math.min(l1, l2);
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// Effective ambient backdrop color obtained by blending [tint] (at 25% alpha)
  /// over [baseColor].
  static Color effectiveBackdrop(Color baseColor, Color tint) =>
      Color.alphaBlend(tint.withValues(alpha: 0.25), baseColor);

  /// Returns an inactive lyric text color guaranteed to meet at least [minContrast]
  /// (default 4.5:1) against [effectiveBackdrop(baseColor, tint)].
  static Color inactiveLyricColor(
    Color baseColor,
    Color tint, {
    Color? preferred,
    double minContrast = 4.5,
  }) {
    final backdrop = effectiveBackdrop(baseColor, tint);
    final isDarkBackdrop = backdrop.computeLuminance() < 0.5;
    final fallbackTarget = isDarkBackdrop
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF000000);
    final start = preferred ?? fallbackTarget;

    // Try dimmed preferred first (depth-of-field), then ramp toward
    // fallbackTarget until >= minContrast.
    for (var step = 0; step <= 10; step++) {
      final candidate = Color.lerp(
        start.withValues(alpha: 1.0),
        fallbackTarget,
        step / 10.0,
      )!;
      if (contrastRatio(candidate, backdrop) >= minContrast) {
        return candidate;
      }
    }
    return fallbackTarget;
  }
}
