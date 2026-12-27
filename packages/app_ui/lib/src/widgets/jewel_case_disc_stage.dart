import 'dart:async';
import 'dart:math' as math;

import 'package:app_ui/src/widgets/shared_artwork_hero.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Tactile acrylic CD Jewel Case stage (`aspectRatio: 1.12`) with:
/// - Stacked 3-layer solid cast shadow (zero Gaussian blur)
/// - Ribbed left polycarbonate spine hinge + 4 corner disc-clip notches
/// - Spinning printed CD in its own [RepaintBoundary] with true center spindle hole
///   and curved matrix-ring text (`CAPSTAN • <format/sampleRate> • <trackNo>`)
/// - Stationary optical glare & dual-wedge iridescent diffraction outside rotation
/// - Smooth 3D Y-axis flip (`0 -> pi`) to [backInlay] when [isFlippedToInfo] is true
/// - Physical track-swap choreography and direct disc gestures (tap, double-tap,
///   horizontal flick, tangential scrub, pointer hover parallax)
class JewelCaseDiscStage extends StatefulWidget {
  const JewelCaseDiscStage({
    required this.trackId,
    required this.artworkUri,
    required this.size,
    required this.isPlaying,
    required this.accentColor,
    required this.backInlay,
    this.thumbnailUri,
    this.sourceId = 'local',
    this.formatLabel = 'FLAC',
    this.trackNumber = 1,
    this.isFlippedToInfo = false,
    this.enableHero = true,
    this.parallax = Offset.zero,
    this.onTapTogglePlay,
    this.onDoubleTapFavorite,
    this.onFlickNext,
    this.onFlickPrevious,
    this.onScrubDeltaSeconds,
    this.onParallaxChanged,
    super.key,
  });

  final String trackId;
  final Uri? artworkUri;
  final Uri? thumbnailUri;
  final String sourceId;
  final double size;
  final bool isPlaying;
  final Color accentColor;
  final Widget backInlay;
  final String formatLabel;
  final int trackNumber;
  final bool isFlippedToInfo;
  final bool enableHero;
  final Offset parallax;
  final VoidCallback? onTapTogglePlay;
  final VoidCallback? onDoubleTapFavorite;
  final VoidCallback? onFlickNext;
  final VoidCallback? onFlickPrevious;
  final ValueChanged<double>? onScrubDeltaSeconds;
  final ValueChanged<Offset>? onParallaxChanged;

  @override
  State<JewelCaseDiscStage> createState() => _JewelCaseDiscStageState();
}

class _JewelCaseDiscStageState extends State<JewelCaseDiscStage>
    with TickerProviderStateMixin {
  late final AnimationController _spinController;
  late final AnimationController _tonearmController;
  late final AnimationController _flipController;
  late final AnimationController _swapController;
  late final AnimationController _detentController;
  late final AnimationController _favRippleController;

  double _manualAngleOffset = 0.0;
  double? _lastTouchAngle;
  double _accumulatedHapticAngle = 0.0;
  int _swapDirection = 1;
  Offset _localParallax = Offset.zero;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _tonearmController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
      value: widget.isPlaying && !widget.isFlippedToInfo ? 1.0 : 0.0,
    );
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
      value: widget.isFlippedToInfo ? 1.0 : 0.0,
    );
    _swapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: 1.0,
    );
    _detentController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      value: 1.0,
    );
    _favRippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
      value: 1.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncSpin();
  }

  @override
  void didUpdateWidget(covariant JewelCaseDiscStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isFlippedToInfo != oldWidget.isFlippedToInfo) {
      if (widget.isFlippedToInfo) {
        unawaited(_flipController.forward());
      } else {
        unawaited(_flipController.reverse());
      }
    }
    if (widget.trackId != oldWidget.trackId) {
      _swapDirection = 1;
      unawaited(HapticFeedback.mediumImpact());
      unawaited(_swapController.forward(from: 0.0));
    }
    if (widget.isPlaying != oldWidget.isPlaying ||
        widget.isFlippedToInfo != oldWidget.isFlippedToInfo) {
      _syncSpin();
      final engaged = widget.isPlaying && !widget.isFlippedToInfo;
      if (engaged) {
        unawaited(_tonearmController.forward());
      } else {
        unawaited(_tonearmController.reverse());
      }
    }
  }

  void _syncSpin() {
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final shouldSpin =
        widget.isPlaying && !widget.isFlippedToInfo && !disableAnim;
    if (_lastTouchAngle != null) return;
    if (shouldSpin) {
      if (!_spinController.isAnimating) {
        unawaited(_spinController.repeat());
      }
    } else if (_spinController.isAnimating) {
      if (disableAnim) {
        _spinController.stop();
      } else {
        final target = _spinController.value + 0.04;
        unawaited(
          _spinController.animateTo(
            target,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _spinController.dispose();
    _tonearmController.dispose();
    _flipController.dispose();
    _swapController.dispose();
    _detentController.dispose();
    _favRippleController.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.onTapTogglePlay == null) return;
    unawaited(_detentController.forward(from: 0.0));
    unawaited(HapticFeedback.selectionClick());
    widget.onTapTogglePlay!();
  }

  void _handleDoubleTap() {
    if (widget.onDoubleTapFavorite == null) return;
    unawaited(_favRippleController.forward(from: 0.0));
    unawaited(HapticFeedback.lightImpact());
    widget.onDoubleTapFavorite!();
  }

  void _onPanStart(DragStartDetails details, Offset center) {
    final delta = details.localPosition - center;
    _lastTouchAngle = math.atan2(delta.dy, delta.dx);
    _accumulatedHapticAngle = 0.0;
    if (_spinController.isAnimating) {
      _spinController.stop();
    }
  }

  void _onPanUpdate(DragUpdateDetails details, Offset center) {
    if (widget.isFlippedToInfo) return;
    final prev = _lastTouchAngle;
    if (prev == null) return;
    final delta = details.localPosition - center;
    final angle = math.atan2(delta.dy, delta.dx);
    var dAngle = angle - prev;
    while (dAngle > math.pi) {
      dAngle -= 2 * math.pi;
    }
    while (dAngle < -math.pi) {
      dAngle += 2 * math.pi;
    }
    _lastTouchAngle = angle;
    setState(() {
      _manualAngleOffset += dAngle;
    });
    _accumulatedHapticAngle += dAngle.abs();
    if (_accumulatedHapticAngle >= 0.22) {
      _accumulatedHapticAngle = 0.0;
      unawaited(HapticFeedback.selectionClick());
    }
    final deltaSeconds = (dAngle / (2 * math.pi)) * 12.0;
    widget.onScrubDeltaSeconds?.call(deltaSeconds);
  }

  void _onPanEnd(DragEndDetails details) {
    _lastTouchAngle = null;
    final vx = details.velocity.pixelsPerSecond.dx;
    if (vx < -520) {
      _swapDirection = 1;
      widget.onFlickNext?.call();
    } else if (vx > 520) {
      _swapDirection = -1;
      widget.onFlickPrevious?.call();
    }
    _syncSpin();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final caseHeight = widget.size;
    final caseWidth = caseHeight * 1.12;
    final spineWidth = caseWidth * 0.09;
    final discSize = caseHeight * 0.88;
    final effectiveParallax = disableAnim
        ? Offset.zero
        : (widget.parallax + _localParallax);
    final matrixText =
        'CAPSTAN • ${widget.formatLabel.toUpperCase()} • ${widget.trackNumber.toString().padLeft(2, '0')}';

    return MouseRegion(
      onHover: disableAnim
          ? null
          : (event) {
              final nx = ((event.localPosition.dx / caseWidth) - 0.5) * 2.0;
              final ny = ((event.localPosition.dy / caseHeight) - 0.5) * 2.0;
              final next = Offset(nx.clamp(-1.0, 1.0), ny.clamp(-1.0, 1.0));
              setState(() => _localParallax = next);
              widget.onParallaxChanged?.call(next);
            },
      onExit: (_) {
        if (_localParallax != Offset.zero) {
          setState(() => _localParallax = Offset.zero);
          widget.onParallaxChanged?.call(Offset.zero);
        }
      },
      child: SizedBox(
        width: caseWidth,
        height: caseHeight,
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _flipController,
            _swapController,
            _detentController,
          ]),
          builder: (context, _) {
            final flipValue = disableAnim
                ? (widget.isFlippedToInfo ? 1.0 : 0.0)
                : Curves.easeInOutCubic.transform(_flipController.value);
            final angle = flipValue * math.pi;
            final showBack = angle > math.pi / 2;

            final detentT = disableAnim ? 1.0 : _detentController.value;
            final detentScale =
                1.0 - 0.015 * math.sin(detentT * math.pi).clamp(0.0, 1.0);

            final swapT = disableAnim
                ? 1.0
                : Curves.easeOutCubic.transform(_swapController.value);
            final swapOffsetX = (1.0 - swapT) * 32.0 * _swapDirection;
            final swapScale = 1.0 + (1.0 - swapT) * 0.03;

            final transform = Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(angle);

            return Transform.scale(
              scale: detentScale,
              child: Transform(
                alignment: Alignment.center,
                transform: transform,
                child: showBack
                    ? Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()..rotateY(math.pi),
                        child: SizedBox(
                          width: caseWidth,
                          height: caseHeight,
                          child: widget.backInlay,
                        ),
                      )
                    : GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _handleTap,
                        onDoubleTap: _handleDoubleTap,
                        onPanStart: (d) => _onPanStart(
                          d,
                          Offset(
                            spineWidth + (caseWidth - spineWidth) / 2,
                            caseHeight / 2,
                          ),
                        ),
                        onPanUpdate: (d) => _onPanUpdate(
                          d,
                          Offset(
                            spineWidth + (caseWidth - spineWidth) / 2,
                            caseHeight / 2,
                          ),
                        ),
                        onPanEnd: _onPanEnd,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Stacked 3-layer solid cast shadow (zero blur)
                            for (var i = 3; i >= 1; i--)
                              Positioned.fill(
                                child: Transform.translate(
                                  offset: Offset(
                                    i * 3.5 + effectiveParallax.dx * 8,
                                    i * 4.5 + effectiveParallax.dy * 8,
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Color(0xFF000000)
                                          .withValues(alpha: 0.14 - i * 0.025),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ),
                              ),

                            // Layer 1: Stationary acrylic tray + ribbed spine hinge
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _JewelTrayPainter(
                                  spineWidth: spineWidth,
                                  accentColor: widget.accentColor,
                                ),
                              ),
                            ),

                            // Layer 2: Rotating printed CD (RepaintBoundary)
                            Positioned(
                              left:
                                  spineWidth +
                                  ((caseWidth - spineWidth - discSize) / 2) +
                                  swapOffsetX,
                              top: (caseHeight - discSize) / 2,
                              width: discSize,
                              height: discSize,
                              child: Transform.scale(
                                scale: swapScale,
                                child: RepaintBoundary(
                                  child: AnimatedBuilder(
                                    animation: _spinController,
                                    builder: (context, child) {
                                      final spinAngle =
                                          _spinController.value * 2 * math.pi +
                                          _manualAngleOffset;
                                      return Transform.rotate(
                                        angle: spinAngle,
                                        child: child,
                                      );
                                    },
                                    child: _PrintedCdFace(
                                      size: discSize,
                                      artworkUri: widget.artworkUri,
                                      thumbnailUri: widget.thumbnailUri,
                                      sourceId: widget.sourceId,
                                      trackId: widget.trackId,
                                      matrixText: matrixText,
                                      enableHero: widget.enableHero,
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Favorite double-tap expanding hairline ring ripple
                            Positioned(
                              left:
                                  spineWidth +
                                  ((caseWidth - spineWidth - discSize) / 2),
                              top: (caseHeight - discSize) / 2,
                              width: discSize,
                              height: discSize,
                              child: IgnorePointer(
                                child: AnimatedBuilder(
                                  animation: _favRippleController,
                                  builder: (context, _) {
                                    final t = _favRippleController.value;
                                    if (t >= 1.0) {
                                      return const SizedBox.shrink();
                                    }
                                    return CustomPaint(
                                      painter: _FavoriteRingRipplePainter(
                                        progress: t,
                                        accentColor: widget.accentColor,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),

                            // Layer 3: Stationary optical glare & dual-wedge diffraction
                            Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: _AcrylicGlarePainter(
                                    spineWidth: spineWidth,
                                    discSize: discSize,
                                    parallax: effectiveParallax,
                                  ),
                                ),
                              ),
                            ),

                            // Layer 4: Animated turntable tonearm pin
                            Positioned(
                              left: spineWidth,
                              top: 0,
                              width: caseWidth - spineWidth,
                              height: caseHeight,
                              child: IgnorePointer(
                                child: CustomPaint(
                                  key: const Key('jewel_case_tonearm_pin'),
                                  painter: _TonearmPinPainter(
                                    armAnimation: _tonearmController,
                                    accentColor: widget.accentColor,
                                    disableAnimations: disableAnim,
                                  ),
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
    );
  }
}

class _PrintedCdFace extends StatelessWidget {
  const _PrintedCdFace({
    required this.size,
    required this.artworkUri,
    required this.thumbnailUri,
    required this.sourceId,
    required this.trackId,
    required this.matrixText,
    required this.enableHero,
  });

  final double size;
  final Uri? artworkUri;
  final Uri? thumbnailUri;
  final String sourceId;
  final String trackId;
  final String matrixText;
  final bool enableHero;

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: _CdRingClipper(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          SharedArtworkHero(
            origin: HeroOrigin.nowPlaying,
            sourceId: sourceId,
            entityId: trackId,
            artworkUri: artworkUri,
            thumbnailUri: thumbnailUri,
            size: size,
            borderRadius: 0,
            enableHero: enableHero,
          ),
          CustomPaint(painter: _CdHubAndMatrixPainter(matrixText: matrixText)),
        ],
      ),
    );
  }
}

/// Clips out the outer disc circle AND the ~11% transparent center spindle hole.
class _CdRingClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2;
    final holeRadius = outerRadius * 0.11;
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: center, radius: outerRadius))
      ..addOval(Rect.fromCircle(center: center, radius: holeRadius));
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _JewelTrayPainter extends CustomPainter {
  const _JewelTrayPainter({
    required this.spineWidth,
    required this.accentColor,
  });

  final double spineWidth;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(4),
    );
    // Translucent polycarbonate tray backing
    canvas.drawRRect(
      outer,
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.16),
    );

    // Ribbed left vertical spine hinge
    final spineRect = Rect.fromLTWH(0, 0, spineWidth, size.height);
    canvas.drawRect(
      spineRect,
      Paint()..color = const Color(0xFF0A0B0E).withValues(alpha: 0.42),
    );
    final ridgePaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.14)
      ..strokeWidth = 1.0;
    for (double y = 6; y < size.height - 6; y += 5) {
      canvas.drawLine(Offset(2, y), Offset(spineWidth - 2, y), ridgePaint);
    }
    canvas.drawLine(
      Offset(spineWidth, 0),
      Offset(spineWidth, size.height),
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.24)
        ..strokeWidth = 1.0,
    );

    // 4 corner disc-clip notches
    final notchPaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final trayLeft = spineWidth + 6;
    final trayRight = size.width - 6;
    const nLen = 9.0;
    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(trayLeft, 6 + nLen)
        ..lineTo(trayLeft, 6)
        ..lineTo(trayLeft + nLen, 6),
      notchPaint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(trayRight - nLen, 6)
        ..lineTo(trayRight, 6)
        ..lineTo(trayRight, 6 + nLen),
      notchPaint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(trayLeft, size.height - 6 - nLen)
        ..lineTo(trayLeft, size.height - 6)
        ..lineTo(trayLeft + nLen, size.height - 6),
      notchPaint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(trayRight - nLen, size.height - 6)
        ..lineTo(trayRight, size.height - 6)
        ..lineTo(trayRight, size.height - 6 - nLen),
      notchPaint,
    );

    // Specular 1.5px rim
    canvas.drawRRect(
      outer,
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant _JewelTrayPainter oldDelegate) =>
      oldDelegate.spineWidth != spineWidth ||
      oldDelegate.accentColor != accentColor;
}

class _CdHubAndMatrixPainter extends CustomPainter {
  const _CdHubAndMatrixPainter({required this.matrixText});

  final String matrixText;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = math.min(size.width, size.height) / 2;
    final holeR = outerR * 0.11;
    final hubR = outerR * 0.34;

    // Translucent polycarbonate hub ring
    canvas.drawCircle(
      center,
      hubR,
      Paint()..color = const Color(0xFFDCE4F0).withValues(alpha: 0.22),
    );
    for (final factor in const [0.16, 0.23, 0.34, 0.98]) {
      canvas.drawCircle(
        center,
        outerR * factor,
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.26)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }
    canvas.drawCircle(
      center,
      holeR,
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Curved matrix-ring text along inner polycarbonate band
    final textR = outerR * 0.27;
    final chars = matrixText.split('');
    if (chars.isNotEmpty) {
      const startAngle = -math.pi * 0.72;
      final stepAngle = (math.pi * 1.44) / math.max(1, chars.length - 1);
      for (var i = 0; i < chars.length; i++) {
        final theta = startAngle + i * stepAngle;
        canvas.save();
        canvas.translate(
          center.dx + textR * math.cos(theta),
          center.dy + textR * math.sin(theta),
        );
        canvas.rotate(theta + math.pi / 2);
        final tp = TextPainter(
          text: TextSpan(
            text: chars[i],
            style: TextStyle(
              fontSize: (outerR * 0.068).clamp(5.5, 9.5),
              fontWeight: FontWeight.w700,
              color: const Color(0xFFFFFFFF).withValues(alpha: 0.65),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CdHubAndMatrixPainter oldDelegate) =>
      oldDelegate.matrixText != matrixText;
}

class _AcrylicGlarePainter extends CustomPainter {
  const _AcrylicGlarePainter({
    required this.spineWidth,
    required this.discSize,
    required this.parallax,
  });

  final double spineWidth;
  final double discSize;
  final Offset parallax;

  @override
  void paint(Canvas canvas, Size size) {
    final shift = Offset(parallax.dx * 10, parallax.dy * 10);
    final discCenter = Offset(
      spineWidth + (size.width - spineWidth) / 2,
      size.height / 2,
    );
    final outerR = discSize / 2;

    // Narrow dual-wedge iridescent diffraction on hub ring & outer bevel
    final iridescent = SweepGradient(
      colors: [
        const Color(0xFF67E8F9).withValues(alpha: 0.0),
        const Color(0xFF67E8F9).withValues(alpha: 0.13),
        const Color(0xFFE2E8F0).withValues(alpha: 0.10),
        const Color(0xFFF9A8D4).withValues(alpha: 0.13),
        const Color(0xFFFDE68A).withValues(alpha: 0.11),
        const Color(0xFF67E8F9).withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.15, 0.30, 0.45, 0.60, 0.78],
      transform: GradientRotation(parallax.dx * 0.45),
    );
    final ringRect = Rect.fromCircle(center: discCenter, radius: outerR);
    canvas.drawCircle(
      discCenter,
      outerR * 0.96,
      Paint()
        ..shader = iridescent.createShader(ringRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = outerR * 0.08,
    );
    canvas.drawCircle(
      discCenter,
      outerR * 0.25,
      Paint()
        ..shader = iridescent.createShader(ringRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = outerR * 0.14,
    );

    // Fixed diagonal white acrylic lid reflection streaks
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
    );
    final streak1 = Path()
      ..moveTo(size.width * 0.18 + shift.dx, 0)
      ..lineTo(size.width * 0.34 + shift.dx, 0)
      ..lineTo(size.width * 0.10 + shift.dx, size.height)
      ..lineTo(-size.width * 0.06 + shift.dx, size.height)
      ..close();
    canvas.drawPath(
      streak1,
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.075),
    );
    final streak2 = Path()
      ..moveTo(size.width * 0.40 + shift.dx, 0)
      ..lineTo(size.width * 0.45 + shift.dx, 0)
      ..lineTo(size.width * 0.21 + shift.dx, size.height)
      ..lineTo(size.width * 0.16 + shift.dx, size.height)
      ..close();
    canvas.drawPath(
      streak2,
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.045),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AcrylicGlarePainter oldDelegate) =>
      oldDelegate.spineWidth != spineWidth ||
      oldDelegate.discSize != discSize ||
      oldDelegate.parallax != parallax;
}

class _FavoriteRingRipplePainter extends CustomPainter {
  const _FavoriteRingRipplePainter({
    required this.progress,
    required this.accentColor,
  });

  final double progress;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) / 2;
    final r = maxR * (0.14 + progress * 0.72);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = accentColor.withValues(alpha: (1.0 - progress) * 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _FavoriteRingRipplePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.accentColor != accentColor;
}

class _TonearmPinPainter extends CustomPainter {
  _TonearmPinPainter({
    required this.armAnimation,
    required this.accentColor,
    required this.disableAnimations,
  }) : super(repaint: armAnimation);

  final Animation<double> armAnimation;
  final Color accentColor;
  final bool disableAnimations;

  @override
  void paint(Canvas canvas, Size size) {
    final t = disableAnimations
        ? armAnimation.value
        : Curves.easeOutCubic.transform(armAnimation.value);
    final pivot = Offset(size.width * 0.90, size.height * 0.10);
    // Swings from parked (near right edge) onto the outer disc groove.
    final angle = 0.08 + t * 0.44;
    final armLength = size.height * 0.44;
    final tip = Offset(
      pivot.dx - math.sin(angle) * armLength,
      pivot.dy + math.cos(angle) * armLength,
    );

    // Subtle shadow
    canvas.drawLine(
      pivot + const Offset(1.5, 2.5),
      tip + const Offset(1.5, 2.5),
      Paint()
        ..color = const Color(0xFF000000).withValues(alpha: 0.38)
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );

    // Tonearm shaft
    canvas.drawLine(
      pivot,
      tip,
      Paint()
        ..color = const Color(0xFFDCE4F0).withValues(alpha: 0.90)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // Pivot base housing
    canvas.drawCircle(pivot, 7.5, Paint()..color = const Color(0xFF1B1E26));
    canvas.drawCircle(
      pivot,
      7.5,
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(pivot, 3.0, Paint()..color = accentColor);

    // Cartridge head & stylus tip
    canvas.drawCircle(tip, 3.2, Paint()..color = accentColor);
  }

  @override
  bool shouldRepaint(covariant _TonearmPinPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.disableAnimations != disableAnimations;
}
