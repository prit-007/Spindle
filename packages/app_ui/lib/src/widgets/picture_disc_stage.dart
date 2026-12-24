import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/shared_artwork_hero.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

/// Permanent Picture-Disc Vinyl Stage for `NowPlayingView`.
///
/// Caches concentric groove paint in a [RepaintBoundary] and keeps specular
/// room lighting stationary while the printed artwork disc rotates underneath.
class PictureDiscStage extends StatefulWidget {
  const PictureDiscStage({
    required this.artworkUri,
    required this.size,
    required this.isPlaying,
    required this.progress,
    required this.accentColor,
    required this.onScrubDeltaSeconds,
    this.vinylFinish = VinylFinish.pressedVinyl,
    this.thumbnailUri,
    this.sourceId,
    this.trackId,
    this.enableHero = true,
    super.key,
  });

  final Uri? artworkUri;
  final Uri? thumbnailUri;
  final String? sourceId;
  final String? trackId;
  final bool enableHero;
  final double size;
  final bool isPlaying;
  final double progress;
  final Color accentColor;
  final VinylFinish vinylFinish;
  final ValueChanged<double> onScrubDeltaSeconds;

  @override
  State<PictureDiscStage> createState() => _PictureDiscStageState();
}

class _PictureDiscStageState extends State<PictureDiscStage>
    with TickerProviderStateMixin {
  late final AnimationController _spinController;
  late final AnimationController _tonearmController;
  late final Animation<double> _tonearmEngage;
  double _manualAngleOffset = 0.0;
  double? _lastTouchAngle;
  double _accumulatedHapticAngle = 0.0;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 9000),
    );
    _tonearmController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: widget.isPlaying ? 1.0 : 0.0,
    );
    _tonearmEngage = CurvedAnimation(
      parent: _tonearmController,
      curve: Curves.easeOutCubic,
    );
    if (widget.isPlaying) {
      unawaited(_spinController.repeat());
    }
  }

  @override
  void didUpdateWidget(covariant PictureDiscStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        unawaited(_tonearmController.forward());
      } else {
        unawaited(_tonearmController.reverse());
      }
    }
    if (_lastTouchAngle != null) return;
    if (widget.isPlaying && !_spinController.isAnimating) {
      unawaited(_spinController.repeat());
    } else if (!widget.isPlaying && _spinController.isAnimating) {
      final target = _spinController.value + 0.03;
      unawaited(
        _spinController.animateTo(
          target,
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  double _angleFromCenter(Offset localPos) {
    final center = Offset(widget.size / 2, widget.size / 2);
    return math.atan2(localPos.dy - center.dy, localPos.dx - center.dx);
  }

  void _onPanStart(DragStartDetails details) {
    _spinController.stop();
    _lastTouchAngle = _angleFromCenter(details.localPosition);
    _accumulatedHapticAngle = 0.0;
    unawaited(HapticFeedback.lightImpact());
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final prev = _lastTouchAngle;
    if (prev == null) return;
    final current = _angleFromCenter(details.localPosition);
    var delta = current - prev;
    if (delta > math.pi) delta -= 2 * math.pi;
    if (delta < -math.pi) delta += 2 * math.pi;

    _lastTouchAngle = current;
    _accumulatedHapticAngle += delta.abs();
    if (_accumulatedHapticAngle >= 0.22) {
      _accumulatedHapticAngle = 0.0;
      unawaited(HapticFeedback.selectionClick());
    }

    setState(() {
      _manualAngleOffset += delta;
    });
    // 1 full rotation (2π rad) ≈ 12 seconds of audio scrub.
    widget.onScrubDeltaSeconds((delta / (2 * math.pi)) * 12.0);
  }

  void _onPanEnd(DragEndDetails details) {
    _lastTouchAngle = null;
    if (widget.isPlaying) {
      unawaited(_spinController.repeat());
    }
  }

  @override
  void dispose() {
    _tonearmController.dispose();
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FTheme.of(context).colors;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final discSize = math.max(24.0, widget.size - 6);

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: GestureDetector(
        key: const Key('picture_disc_gesture'),
        onPanStart: _onPanStart,
        onPanUpdate: _onPanUpdate,
        onPanEnd: _onPanEnd,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // 1. Platter Base Rim
            Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0E1014),
                border: Border.all(color: colors.border, width: 1.5),
              ),
            ),

            // 2. Rotating Picture Disc (Artwork + Cached Micro-Grooves)
            AnimatedBuilder(
              animation: _spinController,
              builder: (context, child) {
                final autoAngle = disableAnimations
                    ? 0.0
                    : _spinController.value * 2 * math.pi;
                return Transform.rotate(
                  angle: autoAngle + _manualAngleOffset,
                  child: child,
                );
              },
              child: RepaintBoundary(
                child: ClipOval(
                  child: SizedBox(
                    width: discSize,
                    height: discSize,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (widget.sourceId != null && widget.trackId != null)
                          SharedArtworkHero(
                            origin: HeroOrigin.nowPlaying,
                            sourceId: widget.sourceId!,
                            entityId: widget.trackId!,
                            artworkUri: widget.artworkUri,
                            thumbnailUri: widget.thumbnailUri,
                            size: discSize,
                            borderRadius: discSize / 2,
                            enableHero: widget.enableHero,
                            active: widget.isPlaying,
                          )
                        else
                          TrackArtwork(
                            uri: widget.artworkUri,
                            thumbnailUri: widget.thumbnailUri,
                            size: discSize,
                            borderRadius: discSize / 2,
                            active: widget.isPlaying,
                          ),
                        CustomPaint(
                          painter: _VinylGroovesPainter(
                            finish: widget.vinylFinish,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 3. Stationary Room-Light Specular Sheen (does NOT rotate)
            IgnorePointer(
              child: ClipOval(
                child: SizedBox(
                  width: discSize,
                  height: discSize,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: SweepGradient(
                        colors: [
                          Color(0x00FFFFFF),
                          Color(0x1EFFFFFF),
                          Color(0x00FFFFFF),
                          Color(0x14FFFFFF),
                          Color(0x00FFFFFF),
                        ],
                        stops: [0.0, 0.14, 0.32, 0.64, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // 4. Center Label Ring & Spindle Hole
            IgnorePointer(
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xCC0A0B0E),
                  border: Border.all(
                    color: widget.accentColor.withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF0A0B0E),
                    border: Border.all(
                      color: const Color(0x66FFFFFF),
                      width: 1.2,
                    ),
                  ),
                ),
              ),
            ),

            // 5. Minimal Tracking Tonearm Indicator (animated pin drop/lift)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _tonearmEngage,
                  builder: (context, _) => CustomPaint(
                    painter: _TonearmPainter(
                      progress: widget.progress.clamp(0.0, 1.0),
                      engage: disableAnimations
                          ? (widget.isPlaying ? 1.0 : 0.0)
                          : _tonearmEngage.value,
                      isPlaying: widget.isPlaying,
                      accentColor: widget.accentColor,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VinylGroovesPainter extends CustomPainter {
  const _VinylGroovesPainter({this.finish = VinylFinish.pressedVinyl});

  final VinylFinish finish;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width / 2;
    final minR = maxR * 0.24;

    if (finish == VinylFinish.brushedGunmetal) {
      canvas.drawCircle(center, maxR, Paint()..color = const Color(0x281B1E26));
    }

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = finish == VinylFinish.clearPictureDisc ? 2.0 : 3.2
      ..color = switch (finish) {
        VinylFinish.pressedVinyl => const Color(0x55000000),
        VinylFinish.brushedGunmetal => const Color(0x889499A6),
        VinylFinish.clearPictureDisc => const Color(0x44FFFFFF),
      };
    canvas.drawCircle(center, maxR - 1.5, rimPaint);

    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = switch (finish) {
        VinylFinish.pressedVinyl => const Color(0x18FFFFFF),
        VinylFinish.brushedGunmetal => const Color(0x28D4D8E0),
        VinylFinish.clearPictureDisc => const Color(0x0DFFFFFF),
      };
    final shadowGroovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = switch (finish) {
        VinylFinish.pressedVinyl => const Color(0x22000000),
        VinylFinish.brushedGunmetal => const Color(0x30000000),
        VinylFinish.clearPictureDisc => const Color(0x10000000),
      };

    var index = 0;
    for (var r = minR; r < maxR - 4; r += 3.5) {
      canvas.drawCircle(
        center,
        r,
        index.isEven ? groovePaint : shadowGroovePaint,
      );
      index++;
    }
  }

  @override
  bool shouldRepaint(covariant _VinylGroovesPainter oldDelegate) =>
      oldDelegate.finish != finish;
}

class _TonearmPainter extends CustomPainter {
  const _TonearmPainter({
    required this.progress,
    required this.engage,
    required this.isPlaying,
    required this.accentColor,
  });

  final double progress;
  final double engage;
  final bool isPlaying;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width * 0.90, size.height * 0.10);
    final armLength = size.width * 0.44;
    const parkedAngle = 1.82;
    final activeAngle = 2.12 + progress * 0.28;
    final angle = parkedAngle + (activeAngle - parkedAngle) * engage;

    final tip = Offset(
      pivot.dx + math.cos(angle) * armLength,
      pivot.dy + math.sin(angle) * armLength,
    );

    final armPaint = Paint()
      ..color = const Color(0xFFD4D7E0)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(pivot, tip, armPaint);

    canvas.drawCircle(pivot, 7.5, Paint()..color = const Color(0xFF1B1E26));
    canvas.drawCircle(
      pivot,
      7.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x44FFFFFF),
    );

    canvas.drawCircle(
      tip,
      3.5,
      Paint()..color = isPlaying ? accentColor : const Color(0xFF8E95A5),
    );
  }

  @override
  bool shouldRepaint(covariant _TonearmPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.engage != engage ||
      oldDelegate.isPlaying != isPlaying ||
      oldDelegate.accentColor != accentColor;
}
