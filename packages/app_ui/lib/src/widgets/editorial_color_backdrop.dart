import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:app_ui/src/theme/now_playing_palette.dart';
import 'package:flutter/widgets.dart';

/// Triplet of WCAG-guarded colors for [EditorialColorBackdrop] and active lyrics.
final class EditorialColorPalette {
  const EditorialColorPalette({
    required this.baseColor,
    required this.bloomColor,
    required this.activeLyricColor,
  });

  final Color baseColor;
  final Color bloomColor;
  final Color activeLyricColor;

  static const Color _darkFloor = Color(0xFF0E1015);
  static const Color _warmGoldFallback = Color(0xFFF6D365);

  /// Guards backdrop luminance so white metadata and [activeLyricColor] retain
  /// >= 4.5:1 WCAG contrast even on bright or pastel album covers.
  static EditorialColorPalette guardLuminance({
    required Color baseColor,
    required Color bloomColor,
    required Color activeLyricColor,
  }) {
    var base = baseColor;
    var bloom = bloomColor;
    final meanLum = (base.computeLuminance() + bloom.computeLuminance()) * 0.5;
    if (meanLum > 0.38 ||
        NowPlayingPalette.contrastRatio(const Color(0xFFFFFFFF), base) < 4.5) {
      for (var step = 1; step <= 12; step++) {
        final t = step / 12.0;
        final candidateBase = Color.lerp(baseColor, _darkFloor, t)!;
        final candidateBloom = Color.lerp(bloomColor, _darkFloor, t * 0.9)!;
        final avg =
            (candidateBase.computeLuminance() +
                candidateBloom.computeLuminance()) *
            0.5;
        base = candidateBase;
        bloom = candidateBloom;
        if (avg <= 0.22 &&
            NowPlayingPalette.contrastRatio(const Color(0xFFFFFFFF), base) >=
                4.5) {
          break;
        }
      }
    }

    var lyric = activeLyricColor;
    if (NowPlayingPalette.contrastRatio(lyric, base) < 4.5) {
      for (var step = 1; step <= 10; step++) {
        final candidate = Color.lerp(lyric, _warmGoldFallback, step / 10.0)!;
        if (NowPlayingPalette.contrastRatio(candidate, base) >= 4.5) {
          lyric = candidate;
          break;
        }
      }
      if (NowPlayingPalette.contrastRatio(lyric, base) < 4.5) {
        lyric = const Color(0xFFFFFFFF);
      }
    }

    return EditorialColorPalette(
      baseColor: base,
      bloomColor: bloom,
      activeLyricColor: lyric,
    );
  }

  static final Map<String, EditorialColorPalette> _cache =
      <String, EditorialColorPalette>{};

  /// Derives and caches an [EditorialColorPalette] off the UI thread via
  /// [Isolate.run] using [seedColor] and [cacheKey].
  static Future<EditorialColorPalette> resolveAsync({
    required Color seedColor,
    required String cacheKey,
  }) async {
    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    final rawArgb = seedColor.toARGB32();
    final result = await Isolate.run(() {
      final r = (rawArgb >> 16) & 0xFF;
      final g = (rawArgb >> 8) & 0xFF;
      final b = rawArgb & 0xFF;
      final baseR = (r * 0.20 + 10).round().clamp(0, 255);
      final baseG = (g * 0.20 + 11).round().clamp(0, 255);
      final baseB = (b * 0.22 + 15).round().clamp(0, 255);
      final bloomR = (r * 0.55 + 16).round().clamp(0, 255);
      final bloomG = (g * 0.55 + 16).round().clamp(0, 255);
      final bloomB = (b * 0.55 + 22).round().clamp(0, 255);
      final baseArgb = (0xFF << 24) | (baseR << 16) | (baseG << 8) | baseB;
      final bloomArgb = (0xFF << 24) | (bloomR << 16) | (bloomG << 8) | bloomB;
      return (baseArgb, bloomArgb);
    });

    final guarded = guardLuminance(
      baseColor: Color(result.$1),
      bloomColor: Color(result.$2),
      activeLyricColor: _warmGoldFallback,
    );
    _cache[cacheKey] = guarded;
    return guarded;
  }

  /// Synchronous guarded palette for immediate first-frame paint.
  static EditorialColorPalette fromSeedSync(Color seedColor) {
    final base = Color.lerp(seedColor, _darkFloor, 0.78)!;
    final bloom = NowPlayingPalette.resolveTint(seedColor);
    return guardLuminance(
      baseColor: base,
      bloomColor: bloom,
      activeLyricColor: _warmGoldFallback,
    );
  }
}

/// Matte liner-note cardstock backdrop with multi-layer color field,
/// cached 64x64 monochrome paper grain, and parallax macro track watermark.
///
/// Never uses `BackdropFilter` or `ShaderMask`; isolated in a [RepaintBoundary].
class EditorialColorBackdrop extends StatefulWidget {
  const EditorialColorBackdrop({
    required this.seedColor,
    required this.cacheKey,
    this.trackNumber,
    this.parallax = Offset.zero,
    this.onBuildForTest,
    super.key,
  });

  final Color seedColor;
  final String cacheKey;
  final int? trackNumber;
  final Offset parallax;
  final VoidCallback? onBuildForTest;

  @override
  State<EditorialColorBackdrop> createState() => _EditorialColorBackdropState();
}

class _EditorialColorBackdropState extends State<EditorialColorBackdrop> {
  static ui.Image? _grainImage;
  static Future<ui.Image?>? _grainFuture;

  late EditorialColorPalette _palette;

  @override
  void initState() {
    super.initState();
    _palette = EditorialColorPalette.fromSeedSync(widget.seedColor);
    _resolvePalette();
    _ensureGrainImage();
  }

  @override
  void didUpdateWidget(covariant EditorialColorBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cacheKey != widget.cacheKey ||
        oldWidget.seedColor != widget.seedColor) {
      _resolvePalette();
    }
  }

  Future<void> _resolvePalette() async {
    final resolved = await EditorialColorPalette.resolveAsync(
      seedColor: widget.seedColor,
      cacheKey: widget.cacheKey,
    );
    if (mounted) {
      setState(() => _palette = resolved);
    }
  }

  void _ensureGrainImage() {
    if (_grainImage != null) return;
    _grainFuture ??= _generateGrainTile().then((img) {
      _grainImage = img;
      if (mounted) setState(() {});
      return img;
    });
  }

  static Future<ui.Image?> _generateGrainTile() async {
    try {
      const size = 64;
      final bytes = Uint8List(size * size * 4);
      var state = 0x13579BDF;
      for (var i = 0; i < size * size; i++) {
        state = (state * 1664525 + 1013904223) & 0x7fffffff;
        final v = 128 + ((state % 97) - 48);
        final offset = i * 4;
        bytes[offset] = v;
        bytes[offset + 1] = v;
        bytes[offset + 2] = v;
        bytes[offset + 3] = 255;
      }
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        bytes,
        size,
        size,
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      return await completer.future;
    } on Object {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    widget.onBuildForTest?.call();
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final effectiveParallax = disableAnim ? Offset.zero : widget.parallax;
    final watermarkText = widget.trackNumber != null && widget.trackNumber! > 0
        ? widget.trackNumber!.toString().padLeft(2, '0')
        : '';

    return RepaintBoundary(
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: _palette.baseColor),
        duration: disableAnim
            ? Duration.zero
            : const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (context, animatedBase, _) {
          final base = animatedBase ?? _palette.baseColor;
          return TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: _palette.bloomColor),
            duration: disableAnim
                ? Duration.zero
                : const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
            builder: (context, animatedBloom, _) {
              final bloom = animatedBloom ?? _palette.bloomColor;
              return CustomPaint(
                painter: _CardstockBackdropPainter(
                  baseColor: base,
                  bloomColor: bloom,
                  grainImage: _grainImage,
                  watermarkText: watermarkText,
                  parallax: effectiveParallax,
                ),
                child: const SizedBox.expand(),
              );
            },
          );
        },
      ),
    );
  }
}

class _CardstockBackdropPainter extends CustomPainter {
  const _CardstockBackdropPainter({
    required this.baseColor,
    required this.bloomColor,
    required this.grainImage,
    required this.watermarkText,
    required this.parallax,
  });

  final Color baseColor;
  final Color bloomColor;
  final ui.Image? grainImage;
  final String watermarkText;
  final Offset parallax;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    // 1. Matte dark gradient base
    canvas.drawRect(rect, Paint()..color = baseColor);

    // 2. Editorial color-field radial bloom
    final bloomCenter = Offset(
      size.width * 0.62 + parallax.dx * 10,
      size.height * 0.34 + parallax.dy * 10,
    );
    final bloomRadius = math.max(size.width, size.height) * 0.72;
    canvas.drawCircle(
      bloomCenter,
      bloomRadius,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                bloomColor.withValues(alpha: 0.42),
                bloomColor.withValues(alpha: 0.0),
              ],
            ).createShader(
              Rect.fromCircle(center: bloomCenter, radius: bloomRadius),
            ),
    );

    // 3. Macro ghost track watermark
    if (watermarkText.isNotEmpty) {
      final fontSize = math.min(size.width, size.height) * 0.56;
      final tp = TextPainter(
        text: TextSpan(
          text: watermarkText,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            letterSpacing: -8,
            color: const Color(0xFFFFFFFF).withValues(alpha: 0.055),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(
          size.width * 0.06 - parallax.dx * 14,
          size.height * 0.08 - parallax.dy * 14,
        ),
      );
    }

    // 4. Deterministic 64x64 monochrome paper grain at 0.035 alpha
    if (grainImage != null) {
      final shader = ImageShader(
        grainImage!,
        TileMode.repeated,
        TileMode.repeated,
        Matrix4.identity().storage,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..shader = shader
          ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.035),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CardstockBackdropPainter oldDelegate) =>
      oldDelegate.baseColor != baseColor ||
      oldDelegate.bloomColor != bloomColor ||
      oldDelegate.grainImage != grainImage ||
      oldDelegate.watermarkText != watermarkText ||
      oldDelegate.parallax != parallax;
}
