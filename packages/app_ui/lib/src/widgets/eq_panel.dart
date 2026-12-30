import 'dart:async';
import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Interactive EQ panel with 10-band and parametric modes,
/// a live frequency-response curve and preset selector.
class EqPanel extends StatefulWidget {
  const EqPanel({
    required this.profile,
    required this.selectedPreset,
    required this.onSelectPreset,
    required this.onBandChanged,
    this.onReset,
    this.parametricMode = false,
    this.selectedParametricBand = 0,
    this.onParametricModeChanged,
    this.onParametricBandChanged,
    this.onFrequencyChanged,
    this.onQChanged,
    this.activeProfileSourceLabel,
    super.key,
  });

  final DspProfile profile;
  final EqPreset? selectedPreset;
  final ValueChanged<EqPreset> onSelectPreset;
  final void Function(int index, double gainDb) onBandChanged;

  /// Resets every band back to flat (0 dB).
  final VoidCallback? onReset;

  /// When true, shows parametric controls (frequency, Q) alongside gain.
  final bool parametricMode;

  /// Currently selected band index for parametric editing.
  final int selectedParametricBand;

  /// Called when parametric mode toggle changes.
  final ValueChanged<bool>? onParametricModeChanged;

  /// Called when the selected parametric band changes.
  final ValueChanged<int>? onParametricBandChanged;

  /// Called when a band's frequency changes.
  final void Function(int index, double frequencyHz)? onFrequencyChanged;

  /// Called when a band's Q changes.
  final void Function(int index, double q)? onQChanged;

  final String? activeProfileSourceLabel;

  @override
  State<EqPanel> createState() => _EqPanelState();
}

class _EqPanelState extends State<EqPanel> {
  late final ValueNotifier<List<EqBand>> _liveBands =
      ValueNotifier<List<EqBand>>(widget.profile.eqBands);
  Timer? _throttleTimer;
  ({int index, double gainDb})? _pendingBand;

  @override
  void didUpdateWidget(covariant EqPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pendingBand == null &&
        oldWidget.profile.eqBands != widget.profile.eqBands) {
      _liveBands.value = widget.profile.eqBands;
    }
  }

  @override
  void dispose() {
    _throttleTimer?.cancel();
    _liveBands.dispose();
    super.dispose();
  }

  void _onLocalBandChanged(int index, double gainDb) {
    final current = _liveBands.value;
    if (index < 0 || index >= current.length) return;
    final clamped = gainDb.clamp(-12.0, 12.0);
    _liveBands.value = [
      for (var i = 0; i < current.length; i++)
        i == index ? current[i].copyWith(gainDb: clamped) : current[i],
    ];
    if (!(_throttleTimer?.isActive ?? false)) {
      widget.onBandChanged(index, clamped);
      _pendingBand = null;
      _throttleTimer = Timer(const Duration(milliseconds: 50), () {
        final pending = _pendingBand;
        _pendingBand = null;
        if (mounted && pending != null) {
          widget.onBandChanged(pending.index, pending.gainDb);
        }
      });
    } else {
      _pendingBand = (index: index, gainDb: clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final bands = widget.profile.eqBands;

    return FCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'Presets',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: colors.mutedForeground,
                  ),
                ),
                if (widget.activeProfileSourceLabel != null) ...[
                  const SizedBox(width: 8),
                  FBadge(
                    key: const Key('eq_profile_source_badge'),
                    variant: FBadgeVariant.secondary,
                    child: Text(widget.activeProfileSourceLabel!),
                  ),
                ],
                const Spacer(),
                if (widget.onReset != null)
                  FButton(
                    key: const Key('eq_reset_button'),
                    size: FButtonSizeVariant.xs,
                    mainAxisSize: MainAxisSize.min,
                    variant: FButtonVariant.outline,
                    prefix: const Icon(FLucideIcons.rotateCcw, size: 13),
                    onPress: () {
                      HapticFeedback.selectionClick();
                      widget.onReset!();
                    },
                    child: const Text('Reset'),
                  ),
                const SizedBox(width: 8),
                FButton.icon(
                  key: const Key('eq_parametric_toggle'),
                  size: FButtonSizeVariant.xs,
                  variant: widget.parametricMode
                      ? FButtonVariant.primary
                      : FButtonVariant.outline,
                  onPress: widget.onParametricModeChanged == null
                      ? null
                      : () => widget.onParametricModeChanged!(
                          !widget.parametricMode,
                        ),
                  child: Icon(
                    widget.parametricMode
                        ? FLucideIcons.slidersHorizontal
                        : FLucideIcons.sliders,
                    size: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in EqPreset.values)
                  FButton(
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    variant: widget.selectedPreset == preset
                        ? FButtonVariant.primary
                        : FButtonVariant.outline,
                    onPress: () {
                      HapticFeedback.selectionClick();
                      widget.onSelectPreset(preset);
                    },
                    child: Text(preset.label),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (widget.parametricMode) ...[
              _ParametricBandEditor(
                bands: bands,
                selectedBand: widget.selectedParametricBand,
                onFrequencyChanged: widget.onFrequencyChanged,
                onQChanged: widget.onQChanged,
                onBandChanged: widget.onBandChanged,
                onBandSelected: widget.onParametricBandChanged,
              ),
            ] else ...[
              SizedBox(
                height: 72,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _EqCurvePainter(
                      bandsListenable: _liveBands,
                      lineColor: colors.primary,
                      gridColor: colors.border,
                      fillColor: colors.primary.withValues(alpha: 0.14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 140,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < bands.length; i++)
                      Expanded(
                        child: RepaintBoundary(
                          child: ValueListenableBuilder<List<EqBand>>(
                            valueListenable: _liveBands,
                            builder: (context, liveBands, _) => _EqBandSlider(
                              band: i < liveBands.length
                                  ? liveBands[i]
                                  : bands[i],
                              onChanged: (gain) => _onLocalBandChanged(i, gain),
                              onReset: () => widget.onBandChanged(i, 0),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EqBandSlider extends StatelessWidget {
  const _EqBandSlider({
    required this.band,
    required this.onChanged,
    required this.onReset,
  });

  final EqBand band;
  final ValueChanged<double> onChanged;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final normalized = ((band.gainDb + 12.0) / 24.0).clamp(0.0, 1.0);
    final gainLabel = band.gainDb == band.gainDb.roundToDouble()
        ? band.gainDb.toStringAsFixed(0)
        : band.gainDb.toStringAsFixed(1);

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '${band.frequencyHz.round()} Hz gain',
      value: '${band.gainDb.toStringAsFixed(1)} dB',
      increasedValue:
          '${(band.gainDb + 0.5).clamp(-12.0, 12.0).toStringAsFixed(1)} dB',
      decreasedValue:
          '${(band.gainDb - 0.5).clamp(-12.0, 12.0).toStringAsFixed(1)} dB',
      onIncrease: () => onChanged((band.gainDb + 0.5).clamp(-12.0, 12.0)),
      onDecrease: () => onChanged((band.gainDb - 0.5).clamp(-12.0, 12.0)),
      child: Column(
        children: [
          Text(
            '${band.gainDb >= 0 ? '+' : ''}$gainLabel',
            style: TextStyle(fontSize: 10, color: colors.mutedForeground),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                void updateFromDy(double dy) {
                  if (constraints.maxHeight <= 0) {
                    return;
                  }
                  final fraction =
                      1.0 - (dy / constraints.maxHeight).clamp(0.0, 1.0);
                  final raw = (fraction * 24.0) - 12.0;
                  final gain = (raw * 2).roundToDouble() / 2;
                  if (gain == 0.0 && band.gainDb != 0.0) {
                    HapticFeedback.selectionClick();
                  }
                  onChanged(gain.clamp(-12.0, 12.0));
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) =>
                      updateFromDy(details.localPosition.dy),
                  onVerticalDragUpdate: (details) =>
                      updateFromDy(details.localPosition.dy),
                  onLongPress: () {
                    HapticFeedback.mediumImpact();
                    onReset();
                  },
                  child: Center(
                    child: Container(
                      width: 6,
                      height: constraints.maxHeight,
                      decoration: BoxDecoration(
                        color: colors.border,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 14,
                            height: 1,
                            color: colors.mutedForeground.withValues(
                              alpha: 0.5,
                            ),
                          ),
                          Align(
                            alignment: Alignment(0, 1.0 - normalized * 2.0),
                            child: Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                borderRadius: BorderRadius.circular(7),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _formatFreq(band.frequencyHz),
            style: TextStyle(fontSize: 10, color: colors.mutedForeground),
          ),
        ],
      ),
    );
  }
}

/// Parametric editor for a single EQ band: frequency, gain, and Q controls.
class _ParametricBandEditor extends StatelessWidget {
  const _ParametricBandEditor({
    required this.bands,
    required this.selectedBand,
    required this.onBandChanged,
    this.onFrequencyChanged,
    this.onQChanged,
    this.onBandSelected,
  });

  final List<EqBand> bands;
  final int selectedBand;
  final void Function(int index, double gainDb) onBandChanged;
  final void Function(int index, double frequencyHz)? onFrequencyChanged;
  final void Function(int index, double q)? onQChanged;
  final ValueChanged<int>? onBandSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    if (bands.isEmpty) return const SizedBox.shrink();

    final band = bands[selectedBand.clamp(0, bands.length - 1)];
    final normalizedFreq = ((band.frequencyHz - 20.0) / (20000.0 - 20.0)).clamp(
      0.0,
      1.0,
    );
    final normalizedQ = ((band.q - 0.1) / (10.0 - 0.1)).clamp(0.0, 1.0);
    final normalizedGain = ((band.gainDb + 12.0) / 24.0).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Parametric Band ${selectedBand + 1}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.mutedForeground,
              ),
            ),
            const Spacer(),
            FButton.icon(
              key: const Key('eq_parametric_prev'),
              size: FButtonSizeVariant.xs,
              variant: FButtonVariant.ghost,
              onPress: selectedBand > 0
                  ? () => onBandSelected?.call(selectedBand - 1)
                  : null,
              child: const Icon(FLucideIcons.chevronLeft, size: 12),
            ),
            FButton.icon(
              key: const Key('eq_parametric_next'),
              size: FButtonSizeVariant.xs,
              variant: FButtonVariant.ghost,
              onPress: selectedBand < bands.length - 1
                  ? () => onBandSelected?.call(selectedBand + 1)
                  : null,
              child: const Icon(FLucideIcons.chevronRight, size: 12),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Frequency slider
        _ParametricSlider(
          key: const Key('eq_parametric_freq'),
          label: 'Frequency',
          value: band.frequencyHz,
          min: 20.0,
          max: 20000.0,
          normalized: normalizedFreq,
          unit: 'Hz',
          onChanged: (v) =>
              onFrequencyChanged?.call(selectedBand, v.clamp(20.0, 20000.0)),
        ),
        const SizedBox(height: 12),
        // Gain slider
        _ParametricSlider(
          key: const Key('eq_parametric_gain'),
          label: 'Gain',
          value: band.gainDb,
          min: -12.0,
          max: 12.0,
          normalized: normalizedGain,
          unit: 'dB',
          onChanged: (v) => onBandChanged(selectedBand, v.clamp(-12.0, 12.0)),
        ),
        const SizedBox(height: 12),
        // Q slider
        _ParametricSlider(
          key: const Key('eq_parametric_q'),
          label: 'Q (Bandwidth)',
          value: band.q,
          min: 0.1,
          max: 10.0,
          normalized: normalizedQ,
          unit: '',
          onChanged: (v) => onQChanged?.call(selectedBand, v.clamp(0.1, 10.0)),
        ),
      ],
    );
  }
}

/// A vertical slider for a parametric EQ parameter.
class _ParametricSlider extends StatelessWidget {
  const _ParametricSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.normalized,
    required this.unit,
    required this.onChanged,
    super.key,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final double normalized;
  final String unit;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final formatted = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.mutedForeground,
              ),
            ),
            Text(
              '$formatted${unit.isNotEmpty ? ' $unit' : ''}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colors.foreground,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            void updateFromDy(double dy) {
              if (constraints.maxHeight <= 0) return;
              final fraction =
                  1.0 - (dy / constraints.maxHeight).clamp(0.0, 1.0);
              final raw = min + fraction * (max - min);
              onChanged(raw);
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (details) =>
                  updateFromDy(details.localPosition.dy),
              child: Center(
                child: Container(
                  width: 6,
                  height: constraints.maxHeight,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 14,
                        height: 1,
                        color: colors.mutedForeground.withValues(alpha: 0.5),
                      ),
                      Align(
                        alignment: Alignment(0, normalized * 2.0 - 1.0),
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

String _formatFreq(double hz) {
  if (hz >= 1000) {
    final khz = hz / 1000;
    return '${khz.toStringAsFixed(khz == khz.roundToDouble() ? 0 : 1)}k';
  }
  return hz.round().toString();
}

class _EqCurvePainter extends CustomPainter {
  const _EqCurvePainter({
    required this.bandsListenable,
    required this.lineColor,
    required this.gridColor,
    required this.fillColor,
  }) : super(repaint: bandsListenable);

  final ValueListenable<List<EqBand>> bandsListenable;
  final Color lineColor;
  final Color gridColor;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final bands = bandsListenable.value;

    final zeroY = size.height / 2;
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, zeroY), Offset(size.width, zeroY), gridPaint);

    if (bands.isEmpty) {
      return;
    }

    final points = <Offset>[];
    for (var i = 0; i < bands.length; i++) {
      final x = bands.length == 1
          ? size.width / 2
          : (i / (bands.length - 1)) * size.width;
      final normalized = ((bands[i].gainDb + 12.0) / 24.0).clamp(0.0, 1.0);
      final y = size.height * (1.0 - normalized);
      points.add(Offset(x, y));
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(path)
      ..lineTo(points.last.dx, zeroY)
      ..lineTo(points.first.dx, zeroY)
      ..close();

    canvas.drawPath(fillPath, Paint()..color = fillColor);
    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );

    final dotPaint = Paint()..color = lineColor;
    for (final p in points) {
      canvas.drawCircle(p, math.min(3.0, size.height * 0.08), dotPaint);
    }
  }

  @override
  bool shouldRepaint(_EqCurvePainter oldDelegate) =>
      lineColor != oldDelegate.lineColor ||
      gridColor != oldDelegate.gridColor ||
      bandsListenable != oldDelegate.bandsListenable;
}
