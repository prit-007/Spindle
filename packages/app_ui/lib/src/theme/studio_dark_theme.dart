import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Unified Metrolist-grade surface, spacing, and radius tokens across all
/// screens and sheets in `app_ui`.
abstract final class StudioTokens {
  static const Color canvas = Color(0xFF0A0B0E);
  static const Color surface = Color(0xFF13151A);
  static const Color elevated = Color(0xFF1B1E26);
  static const Color border = Color(0xFF242832);

  static const double cardRadius = 12.0;
  static const double thumbRadius = 8.0;
  static const double pillRadius = 999.0;
  static const double pageGutter = 16.0;
  static const double headerHeight = 56.0;
  static const double rowExtent = 64.0;
}

/// Visual theme presets for the music player.
enum PlayerThemePreset {
  /// Metrolist-inspired dark OLED studio theme.
  metrolist('Metrolist Dark'),

  /// Sony Walkman / Retro DAP gunmetal & Hi-Res gold-amber theme.
  walkmanRetro('Walkman Retro');

  const PlayerThemePreset(this.label);

  /// Human-readable theme name.
  final String label;
}

/// Tactile surface finishes for the Picture-Disc turntable platter.
enum VinylFinish {
  pressedVinyl('vinyl', 'Pressed Vinyl'),
  brushedGunmetal('gunmetal', 'Brushed Gunmetal'),
  clearPictureDisc('clear', 'Clear Disc');

  const VinylFinish(this.key, this.label);

  final String key;
  final String label;
}

/// Curated Hi-Fi accent palette swatches.
class StudioAccentSwatch {
  const StudioAccentSwatch({
    required this.key,
    required this.label,
    required this.color,
  });

  final String key;
  final String label;
  final Color color;

  static const List<StudioAccentSwatch> all = <StudioAccentSwatch>[
    StudioAccentSwatch(
      key: 'amber',
      label: 'Walkman Amber',
      color: Color(0xFFF59E0B),
    ),
    StudioAccentSwatch(
      key: 'sky',
      label: 'Metrolist Sky',
      color: Color(0xFF38BDF8),
    ),
    StudioAccentSwatch(
      key: 'copper',
      label: 'Copper Tube',
      color: Color(0xFFE87A48),
    ),
    StudioAccentSwatch(
      key: 'emerald',
      label: 'Emerald Studio',
      color: Color(0xFF34D399),
    ),
    StudioAccentSwatch(
      key: 'crimson',
      label: 'Crimson Wax',
      color: Color(0xFFF43F5E),
    ),
    StudioAccentSwatch(
      key: 'indigo',
      label: 'Indigo Tape',
      color: Color(0xFF818CF8),
    ),
  ];
}

/// Builds the active [FThemeData] for [preset] and [touch] form factor.
FThemeData buildStudioDarkTheme({
  required bool touch,
  PlayerThemePreset preset = PlayerThemePreset.walkmanRetro,
  Color? customAccent,
}) {
  final isWalkman = preset == PlayerThemePreset.walkmanRetro;
  final accent =
      customAccent ??
      (isWalkman
          ? const Color(0xFFF59E0B) // Walkman Hi-Res Gold / Amber
          : const Color(0xFF38BDF8)); // Metrolist sky accent
  // Disciplined dark surface ladder (calm, solid, no translucent blur stacks).
  const background = Color(0xFF0A0B0E);
  const surface = Color(0xFF13151A);
  const elevated = Color(0xFF1B1E26);
  const border = Color(0xFF242832);
  const foreground = Color(0xFFF5F5F7);
  const muted = Color(0xFF9499A6);

  final base = FTheme.neutral.dark;

  final theme = touch ? base.touch : base.desktop;

  final colors = theme.colors.copyWith(
    background: background,
    foreground: foreground,
    primary: accent,
    primaryForeground: const Color(0xFF090A0D),
    secondary: surface,
    secondaryForeground: foreground,
    muted: elevated,
    mutedForeground: muted,
    border: border,
  );

  final tabular = <FontFeature>[FontFeature.tabularFigures()];

  final typography = theme.typography.copyWith(
    body: theme.typography.body.copyWith(
      xs3: theme.typography.body.xs3.copyWith(fontFeatures: tabular),
      xs2: theme.typography.body.xs2.copyWith(fontFeatures: tabular),
      xs: theme.typography.body.xs.copyWith(fontFeatures: tabular),
      sm: theme.typography.body.sm.copyWith(fontFeatures: tabular),
      md: theme.typography.body.md.copyWith(fontFeatures: tabular),
      lg: theme.typography.body.lg.copyWith(fontFeatures: tabular),
      xl: theme.typography.body.xl.copyWith(fontFeatures: tabular),
      xl2: theme.typography.body.xl2.copyWith(fontFeatures: tabular),
      xl3: theme.typography.body.xl3.copyWith(fontFeatures: tabular),
      xl4: theme.typography.body.xl4.copyWith(fontFeatures: tabular),
      xl5: theme.typography.body.xl5.copyWith(fontFeatures: tabular),
      xl6: theme.typography.body.xl6.copyWith(fontFeatures: tabular),
      xl7: theme.typography.body.xl7.copyWith(fontFeatures: tabular),
      xl8: theme.typography.body.xl8.copyWith(fontFeatures: tabular),
    ),
  );

  final style = theme.style.copyWith(
    borderWidth: 1.0,
    borderRadius: theme.style.borderRadius.copyWith(
      xs2: BorderRadius.circular(6),
      xs: BorderRadius.circular(8),
      sm: BorderRadius.circular(12),
      md: BorderRadius.circular(12),
      lg: BorderRadius.circular(16),
      xl: BorderRadius.circular(16),
      xl2: BorderRadius.circular(16),
      xl3: BorderRadius.circular(16),
      pill: BorderRadius.circular(999),
    ),
  );

  return FThemeData(
    touch: touch,
    colors: colors,
    typography: typography,
    style: style,
    debugLabel: 'Studio Dark ${touch ? 'Touch' : 'Desktop'}',
  );
}
