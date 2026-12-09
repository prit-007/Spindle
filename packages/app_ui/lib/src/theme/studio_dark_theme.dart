import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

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

/// Builds the active [FThemeData] for [preset] and [touch] form factor.
FThemeData buildStudioDarkTheme({
  required bool touch,
  PlayerThemePreset preset = PlayerThemePreset.walkmanRetro,
}) {
  final isWalkman = preset == PlayerThemePreset.walkmanRetro;
  final accent = isWalkman
      ? const Color(0xFFF59E0B) // Walkman Hi-Res Gold / Amber
      : const Color(0xFF38BDF8); // Metrolist sky accent
  final background = isWalkman
      ? const Color(0xFF0B0B0D)
      : const Color(0xFF090A0D);
  final surface = isWalkman
      ? const Color(0xFF131418)
      : const Color(0xFF12141A);
  final elevated = isWalkman
      ? const Color(0xFF1C1E24)
      : const Color(0xFF1A1D26);
  final border = isWalkman
      ? const Color(0xFF2B2E38)
      : const Color(0xFF252936);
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
      md: BorderRadius.circular(14),
      lg: BorderRadius.circular(16),
      xl: BorderRadius.circular(20),
      xl2: BorderRadius.circular(24),
      xl3: BorderRadius.circular(28),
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
