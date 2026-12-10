import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Interactive 10-band parametric EQ panel with a live frequency-response
/// curve and preset selector.
class EqPanel extends StatelessWidget {
  const EqPanel({
    required this.profile,
    required this.selectedPreset,
    required this.onSelectPreset,
    required this.onBandChanged,
    this.onReset,
    super.key,
  });

  final DspProfile profile;
  final EqPreset? selectedPreset;
  final ValueChanged<EqPreset> onSelectPreset;
  final void Function(int index, double gainDb) onBandChanged;

  /// Resets every band back to flat (0 dB).
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final bands = profile.eqBands;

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
                const Spacer(),
                if (onReset != null)
                  FButton(
                    key: const Key('eq_reset_button'),
                    size: FButtonSizeVariant.xs,
                    mainAxisSize: MainAxisSize.min,
                    variant: FButtonVariant.outline,
                    prefix: const Icon(FLucideIcons.rotateCcw, size: 13),
                    onPress: () {
                      HapticFeedback.selectionClick();
                      onReset!();
                    },
                    child: const Text('Reset'),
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
                    variant: selectedPreset == preset
                        ? FButtonVariant.primary
                        : FButtonVariant.outline,
                    onPress: () {
                      HapticFeedback.selectionClick();
                      onSelectPreset(preset);
                    },
                    child: Text(preset.label),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 72,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _EqCurvePainter(
                    bands: bands,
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
                      child: _EqBandSlider(
                        band: bands[i],
                        onChanged: (gain) => onBandChanged(i, gain),
                        onReset: () => onBandChanged(i, 0),
                      ),
                    ),
                ],
              ),
            ),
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

    return Column(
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
                final fraction = 1.0 - (dy / constraints.maxHeight).clamp(0.0, 1.0);
                final raw = (fraction * 24.0) - 12.0;
                final gain = (raw * 2).roundToDouble() / 2;
                if (gain == 0.0 && band.gainDb != 0.0) {
                  HapticFeedback.selectionClick();
                }
                onChanged(gain.clamp(-12.0, 12.0));
              }

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => updateFromDy(details.localPosition.dy),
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
                          color: colors.mutedForeground.withValues(alpha: 0.5),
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
    required this.bands,
    required this.lineColor,
    required this.gridColor,
    required this.fillColor,
  });

  final List<EqBand> bands;
  final Color lineColor;
  final Color gridColor;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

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
      bands != oldDelegate.bands;
}
