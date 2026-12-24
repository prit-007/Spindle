import 'dart:math' as math;

import 'package:app_ui/src/widgets/audio_equalizer_bars.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Bespoke live-radio tuner stage rendered in [NowPlayingView] instead of the
/// vinyl [PictureDiscStage] when playing an internet radio stream.
class RadioBroadcastStage extends StatelessWidget {
  const RadioBroadcastStage({
    required this.stationId,
    required this.stationTitle,
    required this.size,
    required this.isPlaying,
    required this.accentColor,
    this.artworkUri,
    this.thumbnailUri,
    this.bitrateKbps,
    this.format,
    super.key,
  });

  final String stationId;
  final String stationTitle;
  final double size;
  final bool isPlaying;
  final Color accentColor;
  final Uri? artworkUri;
  final Uri? thumbnailUri;
  final int? bitrateKbps;
  final String? format;

  double get _frequencyMhz {
    final hash = stationId.hashCode.abs() % 200; // 88.0 .. 107.9
    return 88.0 + hash * 0.1;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final clampedSize = size.clamp(140.0, 420.0);
    final artSize = (clampedSize * 0.44).clamp(64.0, 176.0);
    final freq = _frequencyMhz;
    final freqFraction = ((freq - 88.0) / 20.0).clamp(0.0, 1.0);

    return SizedBox(
      key: const Key('radio_broadcast_stage'),
      width: clampedSize,
      height: clampedSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _RadioTunerDialPainter(
                  accentColor: accentColor,
                  borderColor: colors.border,
                  mutedColor: colors.mutedForeground,
                  frequencyFraction: freqFraction,
                  isPlaying: isPlaying,
                ),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF13151A),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isPlaying
                        ? accentColor.withValues(alpha: 0.65)
                        : colors.border,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: isPlaying
                              ? const Color(0xFFEF4444)
                              : colors.mutedForeground,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'ON AIR',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: colors.foreground,
                        ),
                      ),
                      if (isPlaying) ...[
                        const SizedBox(width: 6),
                        AudioEqualizerBars(
                          color: accentColor,
                          isPlaying: true,
                          size: 12,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(height: clampedSize * 0.05),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.45),
                    width: 1.5,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: TrackArtwork(
                    uri: artworkUri,
                    thumbnailUri: thumbnailUri,
                    size: artSize,
                    borderRadius: 14,
                    icon: FLucideIcons.radio,
                    colorSeed: stationTitle,
                  ),
                ),
              ),
              SizedBox(height: clampedSize * 0.05),
              Text(
                '${freq.toStringAsFixed(1)} MHz${bitrateKbps != null ? ' • $bitrateKbps kbps' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: accentColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RadioTunerDialPainter extends CustomPainter {
  const _RadioTunerDialPainter({
    required this.accentColor,
    required this.borderColor,
    required this.mutedColor,
    required this.frequencyFraction,
    required this.isPlaying,
  });

  final Color accentColor;
  final Color borderColor;
  final Color mutedColor;
  final double frequencyFraction;
  final bool isPlaying;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outerRadius = math.min(size.width, size.height) * 0.47;

    // Subtle broadcast signal aura.
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          accentColor.withValues(alpha: isPlaying ? 0.16 : 0.07),
          accentColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: outerRadius));
    canvas.drawCircle(center, outerRadius, glow);

    // Outer tuner ring.
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = borderColor,
    );

    // Concentric signal wave arcs on left & right when playing.
    for (var i = 1; i <= 2; i++) {
      final r = outerRadius * (0.76 + i * 0.07);
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = accentColor.withValues(
          alpha: isPlaying ? (0.30 - i * 0.09) : 0.08,
        );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        -math.pi * 0.22,
        math.pi * 0.44,
        false,
        arcPaint,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        math.pi * 0.78,
        math.pi * 0.44,
        false,
        arcPaint,
      );
    }

    // Precision FM dial ticks along bottom arc.
    const startAngle = math.pi * 0.18;
    const sweepAngle = math.pi * 0.64;
    const tickCount = 24;
    for (var i = 0; i <= tickCount; i++) {
      final t = i / tickCount;
      final angle = startAngle + sweepAngle * t;
      final isMajor = i % 4 == 0;
      final innerR = outerRadius - (isMajor ? 10.0 : 5.5);
      final outerR = outerRadius - 1.5;
      final p1 = Offset(
        center.dx + math.cos(angle) * innerR,
        center.dy + math.sin(angle) * innerR,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * outerR,
        center.dy + math.sin(angle) * outerR,
      );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..strokeWidth = isMajor ? 1.5 : 1.0
          ..color = isMajor ? mutedColor.withValues(alpha: 0.7) : borderColor,
      );
    }

    // Active tuning needle on the bottom arc.
    final needleAngle = startAngle + sweepAngle * frequencyFraction;
    final needleStart = Offset(
      center.dx + math.cos(needleAngle) * (outerRadius - 15),
      center.dy + math.sin(needleAngle) * (outerRadius - 15),
    );
    final needleEnd = Offset(
      center.dx + math.cos(needleAngle) * (outerRadius + 2),
      center.dy + math.sin(needleAngle) * (outerRadius + 2),
    );
    canvas.drawLine(
      needleStart,
      needleEnd,
      Paint()
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = accentColor,
    );
  }

  @override
  bool shouldRepaint(covariant _RadioTunerDialPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.frequencyFraction != frequencyFraction ||
      oldDelegate.isPlaying != isPlaying;
}
