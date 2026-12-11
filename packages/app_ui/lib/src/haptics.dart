import 'package:flutter/services.dart';

/// Typed semantic haptic feedback helper for player controls.
///
/// Separates tactile intent ([press], [confirm], and [toggle]) so buttons and
/// toggles produce consistent, distinguishable feedback without scattering raw
/// [HapticFeedback] calls across widgets.
abstract final class HapticEvent {
  /// Light tactile click for routine button presses and scrub detents.
  static Future<void> press() => HapticFeedback.lightImpact();

  /// Stronger confirmation feedback for committed actions (seek, skip, save).
  static Future<void> confirm() => HapticFeedback.mediumImpact();

  /// Distinct feedback when toggling a setting or mode on vs. off.
  static Future<void> toggle(bool enabled) => enabled
      ? HapticFeedback.mediumImpact()
      : HapticFeedback.selectionClick();
}
