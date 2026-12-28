import 'package:flutter/widgets.dart';

/// Editorial serif display typography for the Lyrical Music Video stage.
///
/// Uses bundled SIL OFL 1.1 `Playfair Display` (`package: app_ui`) with
/// `Cormorant Garamond` and system serif + Indic script fallbacks
/// (`Noto Sans Devanagari`, `Noto Sans Tamil`, `Noto Sans Telugu`,
/// `Noto Sans Malayalam`) so non-Latin lyrics never render missing-glyph boxes.
TextStyle editorialDisplayStyle({
  required double fontSize,
  FontWeight fontWeight = FontWeight.w700,
  FontStyle fontStyle = FontStyle.normal,
  Color? color,
  double height = 1.18,
  double letterSpacing = -0.3,
  List<Shadow>? shadows,
}) {
  return TextStyle(
    package: 'app_ui',
    fontFamily: 'Playfair Display',
    fontFamilyFallback: const [
      'Cormorant Garamond',
      'Noto Serif',
      'Noto Sans Devanagari',
      'Noto Sans Tamil',
      'Noto Sans Telugu',
      'Noto Sans Malayalam',
      'serif',
    ],
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontVariations: [FontVariation('wght', fontWeight.value.toDouble())],
    fontStyle: fontStyle,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
    shadows: shadows,
  );
}
