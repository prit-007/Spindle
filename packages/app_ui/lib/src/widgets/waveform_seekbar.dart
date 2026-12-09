import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Studio-grade interactive waveform seekbar with:
/// - Smooth playhead needle + glow
/// - Live bar magnification & floating time-preview pill while scrubbing
/// - Subtle 60fps breathing pulse near the playhead when [isPlaying] is true
class WaveformSeekbar extends StatefulWidget {
  const WaveformSeekbar({
    required this.peaks,
    required this.color,
    required this.playedColor,
    this.progress = 0,
    this.duration = Duration.zero,
    this.isPlaying = false,
    this.isBuffering = false,
    this.isLiveStream = false,
    this.abLoopStart,
    this.abLoopEnd,
    this.bookmarks = const <Duration>[],
    this.height = 36,
    this.barWidth = 2.0,
    this.barGap = 3.0,
    this.onSeek,
    super.key,
  });

  final List<double> peaks;
  final Color color;
  final Color playedColor;
  final double progress;
  final Duration duration;
  final bool isPlaying;
  final bool isBuffering;
  final bool isLiveStream;
  final double? abLoopStart;
  final double? abLoopEnd;
  final List<Duration> bookmarks;
  final double height;
  final double barWidth;
  final double barGap;
  final ValueChanged<double>? onSeek;

  @override
  State<WaveformSeekbar> createState() => _WaveformSeekbarState();
}

class _WaveformSeekbarState extends State<WaveformSeekbar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  double? _scrubProgress;
  int? _lastHapticDecile;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.isPlaying || widget.isBuffering) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(WaveformSeekbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldPulse = widget.isPlaying || widget.isBuffering;
    final wasPulsing = oldWidget.isPlaying || oldWidget.isBuffering;
    if (shouldPulse != wasPulsing) {
      if (shouldPulse) {
        _pulseController.repeat(reverse: true);
      } else {
        _pulseController.stop();
      }
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  String _formatPreview(double fraction) {
    final totalMs = widget.duration.inMilliseconds;
    final pos = Duration(milliseconds: (totalMs * fraction).round());
    final m = pos.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = pos.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final displayProgress = widget.isLiveStream
        ? 1.0
        : (_scrubProgress ?? widget.progress).clamp(0.0, 1.0);
    final isScrubbing = _scrubProgress != null;
    final disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final canSeek = !widget.isLiveStream && widget.onSeek != null;

    return Semantics(
      label: widget.isLiveStream ? 'Live stream indicator' : 'Audio waveform',
      value: widget.isLiveStream ? 'LIVE' : '${(displayProgress * 100).round()} percent',
      increasedValue:
          '${(math.min(1, displayProgress + 0.05) * 100).round()} percent',
      decreasedValue:
          '${(math.max(0, displayProgress - 0.05) * 100).round()} percent',
      onIncrease: !canSeek
          ? null
          : () => widget.onSeek!(math.min(1, displayProgress + 0.05)),
      onDecrease: !canSeek
          ? null
          : () => widget.onSeek!(math.max(0, displayProgress - 0.05)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          double fractionFromDx(double dx) =>
              width <= 0 ? 0.0 : (dx / width).clamp(0.0, 1.0);

          return Stack(
            clipBehavior: Clip.none,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: !canSeek || width <= 0
                    ? null
                    : (d) => widget.onSeek!(fractionFromDx(d.localPosition.dx)),
                onHorizontalDragStart: !canSeek || width <= 0
                    ? null
                    : (d) {
                        final next = fractionFromDx(d.localPosition.dx);
                        _lastHapticDecile = (next * 10).floor();
                        setState(() => _scrubProgress = next);
                      },
                onHorizontalDragUpdate: !canSeek || width <= 0
                    ? null
                    : (d) {
                        final next = fractionFromDx(d.localPosition.dx);
                        final decile = (next * 10).floor();
                        if (_lastHapticDecile != decile) {
                          _lastHapticDecile = decile;
                          HapticFeedback.selectionClick();
                        }
                        setState(() => _scrubProgress = next);
                      },
                onHorizontalDragEnd: !canSeek
                    ? null
                    : (_) {
                        final target = _scrubProgress;
                        _lastHapticDecile = null;
                        setState(() => _scrubProgress = null);
                        if (target != null) {
                          widget.onSeek!(target);
                        }
                      },
                onHorizontalDragCancel: () {
                  _lastHapticDecile = null;
                  setState(() => _scrubProgress = null);
                },
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, _) => CustomPaint(
                      size: Size(width, widget.height),
                      painter: WaveformPainter(
                        peaks: widget.peaks,
                        progress: displayProgress,
                        color: widget.color,
                        playedColor: widget.playedColor,
                        barWidth: widget.barWidth,
                        barGap: widget.barGap,
                        pulse: ((widget.isPlaying || widget.isBuffering) &&
                                !disableAnimations)
                            ? _pulseController.value
                            : 0.0,
                        isScrubbing: isScrubbing,
                        isBuffering: widget.isBuffering && !disableAnimations,
                        abLoopStart: widget.abLoopStart,
                        abLoopEnd: widget.abLoopEnd,
                        bookmarkFractions: widget.duration.inMilliseconds <= 0
                            ? const <double>[]
                            : widget.bookmarks
                                .map(
                                  (b) =>
                                      (b.inMilliseconds /
                                              widget.duration.inMilliseconds)
                                          .clamp(0.0, 1.0),
                                )
                                .toList(growable: false),
                      ),
                    ),
                  ),
                ),
              ),
              if (isScrubbing && widget.duration > Duration.zero && width > 0)
                Positioned(
                  left: (displayProgress * width - 24).clamp(0.0, math.max(0.0, width - 48)),
                  top: -26,
                  child: Container(
                    key: const Key('waveform_scrub_pill'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: widget.playedColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _formatPreview(displayProgress),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF090A0D),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class WaveformPainter extends CustomPainter {
  const WaveformPainter({
    required this.peaks,
    required this.progress,
    required this.color,
    required this.playedColor,
    required this.barWidth,
    required this.barGap,
    this.pulse = 0.0,
    this.isScrubbing = false,
    this.isBuffering = false,
    this.abLoopStart,
    this.abLoopEnd,
    this.bookmarkFractions = const <double>[],
  });

  final List<double> peaks;
  final double progress;
  final Color color;
  final Color playedColor;
  final double barWidth;
  final double barGap;
  final double pulse;
  final bool isScrubbing;
  final bool isBuffering;
  final double? abLoopStart;
  final double? abLoopEnd;
  final List<double> bookmarkFractions;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final centerY = size.height / 2;
    final clampedProgress = progress.clamp(0.0, 1.0);
    final playheadX = (clampedProgress * size.width)
        .clamp(4.0, math.max(4.0, size.width - 4.0))
        .toDouble();

    if (abLoopStart != null || abLoopEnd != null) {
      final aX = ((abLoopStart ?? 0.0).clamp(0.0, 1.0)) * size.width;
      final bX = ((abLoopEnd ?? 1.0).clamp(0.0, 1.0)) * size.width;
      final left = math.min(aX, bX);
      final right = math.max(aX, bX);
      if (abLoopStart != null && abLoopEnd != null) {
        canvas.drawRect(
          Rect.fromLTRB(left, 2, right, size.height - 2),
          Paint()..color = playedColor.withValues(alpha: 0.12),
        );
      }
      final markerPaint = Paint()
        ..color = playedColor.withValues(alpha: 0.85)
        ..strokeWidth = 2;
      if (abLoopStart != null) {
        canvas.drawLine(
          Offset(aX, 2),
          Offset(aX, size.height - 2),
          markerPaint,
        );
      }
      if (abLoopEnd != null) {
        canvas.drawLine(
          Offset(bX, 2),
          Offset(bX, size.height - 2),
          markerPaint,
        );
      }
    }

    if (isBuffering) {
      final shimmerCenter = (pulse * size.width).clamp(0.0, size.width);
      final bandWidth = size.width * 0.28;
      canvas.drawLine(
        Offset((shimmerCenter - bandWidth * 0.5).clamp(0.0, size.width), centerY),
        Offset((shimmerCenter + bandWidth * 0.5).clamp(0.0, size.width), centerY),
        Paint()
          ..color = playedColor.withValues(alpha: 0.45)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }

    // Unplayed RMS peak capsules (Metrolist + SoundCloud hybrid)
    final step = math.max(3.5, barWidth + barGap);
    final unplayedPaint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = barWidth.clamp(2.0, 3.0);
    for (double x = playheadX + step * 0.6; x <= size.width - 2.0; x += step) {
      final peak = peaks.isEmpty
          ? 0.35
          : peaks[((x / size.width) * peaks.length)
                  .floor()
                  .clamp(0, peaks.length - 1)]
              .clamp(0.12, 1.0);
      final halfH = (size.height * 0.36 * peak).clamp(2.0, size.height * 0.42);
      canvas.drawLine(
        Offset(x, centerY - halfH),
        Offset(x, centerY + halfH),
        unplayedPaint,
      );
    }

    // Played animated squiggly wave (Metrolist / Android 13+ style)
    final waveAmp = pulse > 0 ? (isScrubbing ? 5.5 : 4.2) : 0.0;
    final phaseShift = pulse * 2 * math.pi;
    final wavePath = Path()..moveTo(0, centerY);

    if (waveAmp <= 0.05) {
      wavePath.lineTo(playheadX, centerY);
    } else {
      const wavelength = 22.0;
      for (double x = 0; x <= playheadX; x += 2.0) {
        final edgeFade = math.min(1.0, (playheadX - x) / 10.0);
        final peakScale = peaks.isEmpty
            ? 1.0
            : (0.35 +
                  0.65 *
                      peaks[((x / size.width) * peaks.length)
                              .floor()
                              .clamp(0, peaks.length - 1)]
                          .clamp(0.0, 1.0));
        final y = centerY +
            math.sin((x / wavelength) * 2 * math.pi - phaseShift) *
                waveAmp *
                peakScale *
                edgeFade;
        wavePath.lineTo(x, y);
      }
      wavePath.lineTo(playheadX, centerY);
    }

    // Soft glow under the played wave
    canvas.drawPath(
      wavePath,
      Paint()
        ..color = playedColor.withValues(alpha: 0.28)
        ..strokeWidth = isScrubbing ? 9.0 : 6.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Crisp played wave stroke
    canvas.drawPath(
      wavePath,
      Paint()
        ..color = playedColor
        ..strokeWidth = isScrubbing ? 4.0 : 3.2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Audible-style timestamp bookmark pins along the bottom edge
    if (bookmarkFractions.isNotEmpty) {
      final stemPaint = Paint()
        ..color = const Color(0xFFFBBF24).withValues(alpha: 0.72)
        ..strokeWidth = 1.5;
      final pinPaint = Paint()..color = const Color(0xFFFBBF24);
      for (final frac in bookmarkFractions) {
        final bx = (frac.clamp(0.0, 1.0) * size.width)
            .clamp(3.0, math.max(3.0, size.width - 3.0))
            .toDouble();
        canvas.drawLine(
          Offset(bx, centerY + 3),
          Offset(bx, size.height - 3),
          stemPaint,
        );
        canvas.drawCircle(Offset(bx, size.height - 3), 2.5, pinPaint);
      }
    }

    // Glowing thumb pill / knob
    canvas.drawCircle(
      Offset(playheadX, centerY),
      isScrubbing ? 11.0 : 7.5,
      Paint()..color = playedColor.withValues(alpha: 0.28),
    );
    canvas.drawCircle(
      Offset(playheadX, centerY),
      isScrubbing ? 7.0 : 5.0,
      Paint()..color = playedColor,
    );
    canvas.drawCircle(
      Offset(playheadX, centerY),
      isScrubbing ? 3.0 : 2.2,
      Paint()..color = const Color(0xFFFFFFFF),
    );
  }

  @override
  bool shouldRepaint(WaveformPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      pulse != oldDelegate.pulse ||
      isScrubbing != oldDelegate.isScrubbing ||
      isBuffering != oldDelegate.isBuffering ||
      abLoopStart != oldDelegate.abLoopStart ||
      abLoopEnd != oldDelegate.abLoopEnd ||
      color != oldDelegate.color ||
      playedColor != oldDelegate.playedColor ||
      barWidth != oldDelegate.barWidth ||
      barGap != oldDelegate.barGap ||
      !_peaksEqual(peaks, oldDelegate.peaks) ||
      !_peaksEqual(bookmarkFractions, oldDelegate.bookmarkFractions);

  bool _peaksEqual(List<double> a, List<double> b) {
    if (identical(a, b)) {
      return true;
    }
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}
