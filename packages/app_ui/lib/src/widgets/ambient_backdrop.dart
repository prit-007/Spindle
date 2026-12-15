import 'dart:math' as math;

import 'package:app_ui/src/theme/now_playing_palette.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// Living 4-blob Lissajous mesh gradient painter derived from the active
/// track's [tint] and shifted harmonic swatches.
class MeshBackdropPainter extends CustomPainter {
  const MeshBackdropPainter({
    required this.tint,
    required this.baseColor,
    required this.phase,
  });

  final Color tint;
  final Color baseColor;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawRect(Offset.zero & size, Paint()..color = baseColor);

    final hsl = HSLColor.fromColor(tint);
    final blobColors = <Color>[
      tint.withValues(alpha: 0.26),
      hsl.withHue((hsl.hue + 34) % 360).toColor().withValues(alpha: 0.20),
      hsl
          .withHue((hsl.hue + 320) % 360)
          .withLightness(0.26)
          .toColor()
          .withValues(alpha: 0.18),
      hsl
          .withSaturation(0.55)
          .withLightness(0.20)
          .toColor()
          .withValues(alpha: 0.22),
    ];

    final t = phase * 2 * math.pi;
    final centers = <Offset>[
      Offset(
        size.width * (0.28 + 0.16 * math.sin(t)),
        size.height * (0.24 + 0.14 * math.cos(t * 1.3)),
      ),
      Offset(
        size.width * (0.74 + 0.15 * math.cos(t * 0.9)),
        size.height * (0.32 + 0.16 * math.sin(t * 1.1)),
      ),
      Offset(
        size.width * (0.35 + 0.18 * math.sin(t * 0.7 + 1.2)),
        size.height * (0.72 + 0.12 * math.cos(t * 1.2)),
      ),
      Offset(
        size.width * (0.72 + 0.14 * math.cos(t * 1.1 + 2.1)),
        size.height * (0.76 + 0.12 * math.sin(t * 0.8)),
      ),
    ];

    final radius = math.max(size.width, size.height) * 0.62;
    for (var i = 0; i < 4; i++) {
      final rect = Rect.fromCircle(center: centers[i], radius: radius);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [blobColors[i], blobColors[i].withValues(alpha: 0.0)],
        ).createShader(rect);
      canvas.drawCircle(centers[i], radius, paint);
    }
  }

  @override
  bool shouldRepaint(MeshBackdropPainter oldDelegate) =>
      tint != oldDelegate.tint ||
      baseColor != oldDelegate.baseColor ||
      phase != oldDelegate.phase;
}

/// Artwork-driven ambient backdrop for the Now Playing surface.
///
/// Renders a 4-blob animated mesh gradient ([MeshBackdropPainter]) beneath a
/// 96px blurred artwork wash and a 500ms tint veil (falling back to a static
/// gradient in [liteMode]).
class AmbientBackdrop extends StatefulWidget {
  const AmbientBackdrop({
    required this.tint,
    required this.baseColor,
    this.artworkUri,
    this.enableBlur = true,
    this.liteMode = false,
    this.isPlaying = false,
    this.scrubPreview,
    this.trackDuration,
    super.key,
  });

  final Uri? artworkUri;
  final Color tint;
  final Color baseColor;
  final bool enableBlur;
  final bool liteMode;
  final bool isPlaying;
  final ValueListenable<Duration?>? scrubPreview;
  final Duration? trackDuration;

  @override
  State<AmbientBackdrop> createState() => _AmbientBackdropState();
}

class _AmbientBackdropState extends State<AmbientBackdrop>
    with SingleTickerProviderStateMixin {
  /// 12s cycle quantised to 30fps so the mesh never repaints at 90/120Hz.
  static const _meshSteps = 12 * 30;

  late final AnimationController _meshController;

  @override
  void initState() {
    super.initState();
    _meshController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _syncMesh();
  }

  void _syncMesh() {
    final shouldAnimate = widget.isPlaying && !widget.liteMode;
    if (shouldAnimate && !_meshController.isAnimating) {
      _meshController.repeat();
    } else if (!shouldAnimate && _meshController.isAnimating) {
      _meshController.stop();
    }
  }

  @override
  void didUpdateWidget(AmbientBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMesh();
  }

  @override
  void dispose() {
    _meshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final resolvedTint = NowPlayingPalette.resolveTint(widget.tint);
    final tintDuration = disableAnimations
        ? Duration.zero
        : (widget.liteMode
              ? const Duration(milliseconds: 250)
              : const Duration(milliseconds: 500));

    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!widget.liteMode && !disableAnimations)
            AnimatedBuilder(
              animation: Listenable.merge([
                _meshController,
                if (widget.scrubPreview != null) widget.scrubPreview!,
              ]),
              builder: (context, _) {
                final basePhase =
                    (_meshController.value * _meshSteps).floor() / _meshSteps;
                var scrubOffset = 0.0;
                final previewPos = widget.scrubPreview?.value;
                final totalMs = widget.trackDuration?.inMilliseconds ?? 0;
                if (previewPos != null && totalMs > 0) {
                  scrubOffset =
                      (previewPos.inMilliseconds / totalMs).clamp(0.0, 1.0) *
                      0.45;
                }
                final phase = (basePhase + scrubOffset) % 1.0;
                return CustomPaint(
                  painter: MeshBackdropPainter(
                    tint: resolvedTint,
                    baseColor: widget.baseColor,
                    phase: phase,
                  ),
                );
              },
            )
          else
            ColoredBox(color: widget.baseColor),
          AnimatedContainer(
            duration: tintDuration,
            curve: Curves.easeInOutCubic,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  resolvedTint.withValues(alpha: 0.20),
                  widget.baseColor.withValues(alpha: 0.46),
                  widget.baseColor.withValues(alpha: 0.30),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
