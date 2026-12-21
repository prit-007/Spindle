import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/widgets/shared_artwork_hero.dart';

/// The visual stage mode for the now-playing centerpiece.
enum _HeroStageMode { cover, spectrum, deck }

/// Upgrades the `NowPlayingView` centerpiece so it receives the
/// `SharedArtworkHero` flight cleanly, adds Audible/YouTube-style left/right
/// edge double-tap seeking (`-15s` / `+30s`) with a brief feedback badge,
/// and cycles between **Cover Art**, **Spectrum Analyzer**, and **Retro Deck**.
///
/// Adds **3D Sleeve Tilt + Specular Sheen**: pointer hover / gyroscope tilt
/// drives a `Matrix4` perspective rotation (±4°) on the album artwork, paired
/// with a `SpecularSheenPainter` that draws a diagonal light sheen shifting
/// across the sleeve as it tilts — giving static cover art the tactile weight
/// of a physical vinyl jacket or CD jewel case.
class NowPlayingHeroStage extends StatefulWidget {
  const NowPlayingHeroStage({
    required this.sourceId,
    required this.trackId,
    required this.artworkUri,
    this.thumbnailUri,
    required this.size,
    required this.isPlaying,
    required this.accentColor,
    this.spectrumBuilder,
    this.deckBuilder,
    required this.onJumpSeconds,
    this.enableHero = true,
    super.key,
  });

  final String sourceId;
  final String trackId;
  final Uri? artworkUri;
  final Uri? thumbnailUri;
  final double size;
  final bool isPlaying;
  final Color accentColor;
  final WidgetBuilder? spectrumBuilder;
  final WidgetBuilder? deckBuilder;
  final ValueChanged<int> onJumpSeconds;
  final bool enableHero;

  @override
  State<NowPlayingHeroStage> createState() => _NowPlayingHeroStageState();
}

class _NowPlayingHeroStageState extends State<NowPlayingHeroStage> {
  _HeroStageMode _mode = _HeroStageMode.cover;
  String? _jumpFeedbackLabel;
  Timer? _feedbackTimer;

  /// Tilt offset in [-1, 1] for X (left/right) and Y (top/bottom).
  /// Driven by pointer hover on desktop / touch drag on mobile.
  final ValueNotifier<Offset> _tilt = ValueNotifier<Offset>(Offset.zero);

  void _triggerEdgeJump(int seconds) {
    HapticFeedback.selectionClick();
    widget.onJumpSeconds(seconds);
    _feedbackTimer?.cancel();
    setState(() {
      _jumpFeedbackLabel = seconds < 0 ? '${seconds}s' : '+${seconds}s';
    });
    _feedbackTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _jumpFeedbackLabel = null);
    });
  }

  void _cycleMode() {
    HapticFeedback.selectionClick();
    setState(() {
      _mode = _HeroStageMode
          .values[(_mode.index + 1) % _HeroStageMode.values.length];
    });
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final size = box.size;
    final local = box.globalToLocal(event.position);
    // Normalize to [-1, 1]: center is 0, edges are ±1
    final dx = ((local.dx / size.width) - 0.5) * 2.0;
    final dy = ((local.dy / size.height) - 0.5) * 2.0;
    _tilt.value = Offset(dx.clamp(-1.0, 1.0), dy.clamp(-1.0, 1.0));
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _tilt.value = Offset.zero;
  }

  @override
  void dispose() {
    _feedbackTimer?.cancel();
    _tilt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FTheme.of(context).colors;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final scale = (widget.isPlaying || disableAnimations) ? 1.0 : 0.94;

    final (modeIcon, modeLabel) = switch (_mode) {
      _HeroStageMode.cover => (FLucideIcons.audioWaveform, 'Spectrum'),
      _HeroStageMode.spectrum => (FLucideIcons.disc3, 'Deck'),
      _HeroStageMode.deck => (FLucideIcons.image, 'Cover'),
    };

    return AnimatedScale(
      scale: scale,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Listener(
          onPointerMove: _onPointerMove,
          onPointerCancel: _onPointerCancel,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 4. Specular sheen overlay — diagonal light band that shifts
              // with tilt, painted on top of the artwork.
              ValueListenableBuilder<Offset>(
                valueListenable: _tilt,
                builder: (context, tilt, _) {
                  return RepaintBoundary(
                    child: CustomPaint(
                      size: Size(widget.size, widget.size),
                      painter: SpecularSheenPainter(
                        tiltX: tilt.dx,
                        tiltY: tilt.dy,
                        accentColor: widget.accentColor,
                        isPlaying: widget.isPlaying,
                      ),
                    ),
                  );
                },
              ),

              // 1. Primary Hero Stage Content with 3D sleeve tilt
              if (_mode == _HeroStageMode.cover)
                ValueListenableBuilder<Offset>(
                  valueListenable: _tilt,
                  builder: (context, tilt, _) {
                    // ±4° rotation on X and Y axes based on tilt
                    final tiltXRad = tilt.dy * 0.07; // pitch (up/down)
                    final tiltYRad = -tilt.dx * 0.07; // yaw (left/right)
                    final matrix = Matrix4.identity()
                      ..setEntry(3, 2, 0.001) // perspective
                      ..rotateX(tiltXRad)
                      ..rotateY(tiltYRad);

                    return Transform(
                      transform: matrix,
                      alignment: FractionalOffset.center,
                      child: SharedArtworkHero(
                        origin: HeroOrigin.nowPlaying,
                        sourceId: widget.sourceId,
                        entityId: widget.trackId,
                        artworkUri: widget.artworkUri,
                        thumbnailUri: widget.thumbnailUri,
                        size: widget.size,
                        borderRadius: 24,
                        enableHero: widget.enableHero,
                        active: widget.isPlaying,
                        shadowColor: widget.accentColor.withValues(
                          alpha: widget.isPlaying ? 0.34 : 0.16,
                        ),
                      ),
                    );
                  },
                )
              else
                RepaintBoundary(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      decoration: BoxDecoration(
                        color: colors.secondary,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: colors.border),
                      ),
                      padding: const EdgeInsets.all(18),
                      child: _mode == _HeroStageMode.spectrum
                          ? (widget.spectrumBuilder?.call(context) ??
                                const SizedBox.shrink())
                          : (widget.deckBuilder?.call(context) ??
                                const SizedBox.shrink()),
                    ),
                  ),
                ),

              // 2. Left / Right Edge Double-Tap Jump Zones (-15s / +30s)
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onDoubleTap: () => _triggerEdgeJump(-15),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onDoubleTap: () => _triggerEdgeJump(30),
                    ),
                  ),
                ],
              ),

              // 3. Transient Jump Feedback Badge
              if (_jumpFeedbackLabel != null)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xD90B0C10),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: widget.accentColor.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      _jumpFeedbackLabel!,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: widget.accentColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),

              // 4. Bottom-Right Stage Mode Pill
              if (widget.spectrumBuilder != null && widget.deckBuilder != null)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: GestureDetector(
                    key: const Key('artwork_visualizer_toggle'),
                    onTap: _cycleMode,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xCC0B0C10),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0x28FFFFFF)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(modeIcon, size: 14, color: widget.accentColor),
                          const SizedBox(width: 5),
                          Text(
                            modeLabel,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFF4F4F6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// CustomPainter that draws a diagonal specular light sheen across the
/// album sleeve, shifting with the tilt values to simulate a physical
/// light reflecting off a glossy vinyl jacket or CD jewel case.
class SpecularSheenPainter extends CustomPainter {
  const SpecularSheenPainter({
    required this.tiltX,
    required this.tiltY,
    required this.accentColor,
    this.isPlaying = false,
  });

  /// Normalized horizontal tilt in [-1, 1].
  final double tiltX;

  /// Normalized vertical tilt in [-1, 1].
  final double tiltY;

  final Color accentColor;
  final bool isPlaying;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final center = size.center(Offset.zero);
    final diagonal = math.sqrt(
      size.width * size.width + size.height * size.height,
    );

    // Sheen band: a soft diagonal gradient that shifts with tilt.
    // When tiltX > 0 (tilted right), sheen moves toward top-left.
    // When tiltY > 0 (tilted down), sheen moves toward bottom-right.
    final shiftX = tiltX * size.width * 0.15;
    final shiftY = tiltY * size.height * 0.15;
    final sheenCenter = Offset(center.dx + shiftX, center.dy + shiftY);

    // Diagonal sheen ellipse using a radial gradient mask
    final sheenGradient = RadialGradient(
      center: Alignment(tiltX * 0.5, tiltY * 0.5),
      radius: 0.9,
      colors: [
        const Color(0x00000000),
        accentColor.withValues(alpha: isPlaying ? 0.22 : 0.12),
        const Color(0x00000000),
      ],
      stops: const [0.4, 0.65, 0.9],
    );

    canvas.save();
    canvas.translate(sheenCenter.dx, sheenCenter.dy);
    canvas.rotate(math.pi / 4);
    final sheenPaint = Paint()..blendMode = BlendMode.screen;
    sheenPaint.shader = sheenGradient.createShader(
      Rect.fromCenter(
        center: Offset.zero,
        width: diagonal * 0.5,
        height: diagonal * 0.12,
      ),
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset.zero,
        width: diagonal * 0.5,
        height: diagonal * 0.12,
      ),
      sheenPaint,
    );
    canvas.restore();

    // Subtle vignette around edges when tilted
    final vignette = RadialGradient(
      center: Alignment.center,
      radius: 0.85,
      colors: [
        const Color(0xFF000000)
            .withValues(alpha: 0.08 + (tiltX.abs() + tiltY.abs()) * 0.04),
        const Color(0x00000000),
      ],
      stops: const [0.5, 1.0],
    );
    final vignettePaint = Paint()..blendMode = BlendMode.darken;
    vignettePaint.shader = vignette.createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, vignettePaint);
  }

  @override
  bool shouldRepaint(covariant SpecularSheenPainter old) =>
      old.tiltX != tiltX ||
      old.tiltY != tiltY ||
      old.accentColor != accentColor ||
      old.isPlaying != isPlaying;
}
