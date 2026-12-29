import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Computes the minimum scrim opacity (`0.0..1.0`) needed to guarantee a
/// WCAG 2.1 `4.5:1` contrast ratio between [textColor] and every color in
/// [backgrounds] (ported from Metrolist's `LyricsContrastScrim.kt`).
double computeLyricsContrastScrimAlpha({
  required Color textColor,
  required List<Color> backgrounds,
}) {
  if (backgrounds.isEmpty) return 0.0;
  final textLum = textColor.computeLuminance();
  final scrimColor = textLum > 0.5
      ? const Color(0xFF000000)
      : const Color(0xFFFFFFFF);

  bool readable(double alpha) {
    for (final bg in backgrounds) {
      final blended = Color.lerp(bg, scrimColor, alpha)!;
      final bgLum = blended.computeLuminance();
      final ratio =
          (math.max(textLum, bgLum) + 0.05) / (math.min(textLum, bgLum) + 0.05);
      if (ratio < 4.5) return false;
    }
    return true;
  }

  if (readable(0.0)) return 0.0;
  var low = 0.0;
  var high = 1.0;
  for (var i = 0; i < 16; i++) {
    final mid = (low + high) * 0.5;
    if (readable(mid)) {
      high = mid;
    } else {
      low = mid;
    }
  }
  return high;
}

/// Lightweight contrast scrim over artwork backdrops for legible lyrics.
/// Uses solid/gradient `DecoratedBox` layers with zero `BackdropFilter` or
/// `ShaderMask` overhead.
class LyricsContrastScrim extends StatelessWidget {
  const LyricsContrastScrim({
    required this.backgroundColors,
    this.foregroundColor = const Color(0xFFFFFFFF),
    this.visible = true,
    super.key,
  });

  final List<Color> backgroundColors;
  final Color foregroundColor;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    final alpha = computeLyricsContrastScrimAlpha(
      textColor: foregroundColor,
      backgrounds: backgroundColors,
    );
    if (alpha <= 0.0) return const SizedBox.shrink();

    final scrimBase = foregroundColor.computeLuminance() > 0.5
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);

    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(color: scrimBase.withValues(alpha: alpha)),
      ),
    );
  }
}
