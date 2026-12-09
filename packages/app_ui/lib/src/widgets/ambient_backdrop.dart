import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:app_ui/src/theme/now_playing_palette.dart';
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
      tint.withValues(alpha: 0.44),
      hsl.withHue((hsl.hue + 34) % 360).toColor().withValues(alpha: 0.34),
      hsl.withHue((hsl.hue + 320) % 360).withLightness(0.26).toColor().withValues(alpha: 0.32),
      hsl.withSaturation(0.55).withLightness(0.20).toColor().withValues(alpha: 0.36),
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
    super.key,
  });

  final Uri? artworkUri;
  final Color tint;
  final Color baseColor;
  final bool enableBlur;
  final bool liteMode;
  final bool isPlaying;

  @override
  State<AmbientBackdrop> createState() => _AmbientBackdropState();
}

class _AmbientBackdropState extends State<AmbientBackdrop>
    with SingleTickerProviderStateMixin {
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

  ImageProvider? _imageProvider() {
    final uri = widget.artworkUri;
    if (uri == null) return null;
    if (uri.scheme == 'http' || uri.scheme == 'https') {
      return ResizeImage(NetworkImage(uri.toString()), width: 96, height: 96);
    }
    if (uri.scheme == 'file') {
      return ResizeImage(FileImage(File.fromUri(uri)), width: 96, height: 96);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final provider = _imageProvider();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final resolvedTint = NowPlayingPalette.resolveTint(widget.tint);
    final crossFadeDuration = disableAnimations
        ? Duration.zero
        : (widget.liteMode
            ? const Duration(milliseconds: 300)
            : const Duration(milliseconds: 600));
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
              animation: _meshController,
              builder: (context, _) => CustomPaint(
                painter: MeshBackdropPainter(
                  tint: resolvedTint,
                  baseColor: widget.baseColor,
                  phase: _meshController.value,
                ),
              ),
            ),
          AnimatedSwitcher(
            duration: crossFadeDuration,
            switchInCurve: Curves.easeInOut,
            switchOutCurve: Curves.easeInOut,
            child: (widget.enableBlur &&
                    !widget.liteMode &&
                    provider != null &&
                    !disableAnimations)
                ? SizedBox.expand(
                    key: ValueKey(widget.artworkUri.toString()),
                    child: Transform.scale(
                      scale: 1.15,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                        child: Opacity(
                          opacity: 0.45,
                          child: Image(
                            image: provider,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.low,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.expand(key: ValueKey('no-blur-backdrop')),
          ),
          AnimatedContainer(
            duration: tintDuration,
            curve: Curves.easeInOutCubic,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  resolvedTint.withValues(alpha: 0.28),
                  widget.baseColor.withValues(alpha: 0.84),
                  widget.baseColor,
                ],
                stops: const [0.0, 0.62, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
