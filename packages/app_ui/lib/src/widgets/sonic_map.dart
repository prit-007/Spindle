import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Projected 2D acoustic point for a [Track].
final class _SonicPoint {
  const _SonicPoint({
    required this.track,
    required this.x,
    required this.y,
    required this.color,
  });

  final Track track;
  final double x; // 0.0 (Warm/Dark) .. 1.0 (Bright/Crisp)
  final double y; // 0.0 (High Energy) .. 1.0 (Calm/Ambient)
  final Color color;

  factory _SonicPoint.fromEmbedding(
    Track track,
    List<double>? embedding, {
    required Color fallbackAccent,
  }) {
    double brightness;
    double calmness;
    if (embedding != null && embedding.length >= 11) {
      brightness = (0.55 * embedding[3] + 0.45 * embedding[4]).clamp(
        0.06,
        0.94,
      );
      final energy =
          (0.50 * embedding[1] + 0.30 * embedding[0] + 0.20 * embedding[10])
              .clamp(0.06, 0.94);
      calmness = (1.0 - energy).clamp(0.06, 0.94);
    } else {
      final h = track.id.hashCode.abs();
      brightness = 0.12 + ((h % 76) / 100.0);
      calmness = 0.12 + (((h ~/ 97) % 76) / 100.0);
    }
    final hue = (brightness * 220 + calmness * 90) % 360;
    final tint = embedding != null
        ? HSLColor.fromAHSL(1, hue, 0.65, 0.58).toColor()
        : fallbackAccent;
    return _SonicPoint(track: track, x: brightness, y: calmness, color: tint);
  }
}

/// Starfield 2D projection painter of the library's 16D acoustic embeddings.
class _SonicMapPainter extends CustomPainter {
  const _SonicMapPainter({
    required this.points,
    required this.selectedIds,
    required this.lassoPoints,
    required this.accentColor,
    required this.gridColor,
  });

  final List<_SonicPoint> points;
  final Set<String> selectedIds;
  final List<Offset> lassoPoints;
  final Color accentColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // Crosshair axes: Warm<->Bright (X), Calm<->Energy (Y)
    final axisPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.24)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height * 0.5),
      Offset(size.width, size.height * 0.5),
      axisPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.5, 0),
      Offset(size.width * 0.5, size.height),
      axisPaint,
    );

    if (lassoPoints.length > 2) {
      final path = Path()..moveTo(lassoPoints.first.dx, lassoPoints.first.dy);
      for (final p in lassoPoints.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()..color = accentColor.withValues(alpha: 0.14),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = accentColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }

    for (final pt in points) {
      final cx = pt.x * size.width;
      final cy = pt.y * size.height;
      final selected = selectedIds.contains(pt.track.id);
      if (selected) {
        canvas.drawCircle(
          Offset(cx, cy),
          9,
          Paint()..color = pt.color.withValues(alpha: 0.34),
        );
      }
      canvas.drawCircle(
        Offset(cx, cy),
        selected ? 5.2 : 3.6,
        Paint()..color = pt.color.withValues(alpha: selected ? 1.0 : 0.78),
      );
    }
  }

  @override
  bool shouldRepaint(_SonicMapPainter oldDelegate) =>
      points != oldDelegate.points ||
      selectedIds.length != oldDelegate.selectedIds.length ||
      lassoPoints.length != oldDelegate.lassoPoints.length;
}

/// Interactive 2D Sonic Map sheet with lasso region playlist generation.
class SonicMapSheet extends StatefulWidget {
  const SonicMapSheet({
    required this.tracks,
    required this.embeddings,
    required this.accentColor,
    required this.onPlaySelection,
    super.key,
  });

  final List<Track> tracks;
  final Map<String, List<double>> embeddings;
  final Color accentColor;
  final ValueChanged<List<Track>> onPlaySelection;

  @override
  State<SonicMapSheet> createState() => _SonicMapSheetState();
}

class _SonicMapSheetState extends State<SonicMapSheet> {
  late final List<_SonicPoint> _points;
  final List<Offset> _lasso = [];
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _points = [
      for (final t in widget.tracks)
        _SonicPoint.fromEmbedding(
          t,
          widget.embeddings[t.id],
          fallbackAccent: widget.accentColor,
        ),
    ];
  }

  void _updateSelection(Size size) {
    if (_lasso.isEmpty || size.isEmpty) return;
    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;
    for (final p in _lasso) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }
    _selectedIds.clear();
    for (final pt in _points) {
      final px = pt.x * size.width;
      final py = pt.y * size.height;
      if (px >= minX && px <= maxX && py >= minY && py <= maxY) {
        _selectedIds.add(pt.track.id);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final selectedTracks = _points
        .where((p) => _selectedIds.contains(p.track.id))
        .map((p) => p.track)
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Drag across any region to lasso a custom AI mood mix.',
          style: TextStyle(fontSize: 12, color: colors.mutedForeground),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final mapSize = Size(constraints.maxWidth, constraints.maxHeight);
              return GestureDetector(
                onPanStart: (d) {
                  setState(() {
                    _lasso
                      ..clear()
                      ..add(d.localPosition);
                    _updateSelection(mapSize);
                  });
                },
                onPanUpdate: (d) {
                  setState(() {
                    _lasso.add(d.localPosition);
                    _updateSelection(mapSize);
                  });
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.secondary,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: colors.border),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CustomPaint(
                        painter: _SonicMapPainter(
                          points: _points,
                          selectedIds: _selectedIds,
                          lassoPoints: List.of(_lasso),
                          accentColor: widget.accentColor,
                          gridColor: colors.border,
                        ),
                      ),
                      Positioned(
                        left: 10,
                        top: 8,
                        child: Text(
                          'HIGH ENERGY',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: colors.mutedForeground,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 10,
                        bottom: 8,
                        child: Text(
                          'WARM / CALM',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: colors.mutedForeground,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 10,
                        bottom: 8,
                        child: Text(
                          'BRIGHT / CRISP',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: colors.mutedForeground,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        FButton(
          key: const Key('play_sonic_map_selection'),
          variant: selectedTracks.isEmpty
              ? FButtonVariant.outline
              : FButtonVariant.primary,
          onPress: selectedTracks.isEmpty
              ? null
              : () => widget.onPlaySelection(selectedTracks),
          child: Text(
            selectedTracks.isEmpty
                ? 'Draw Lasso to Select Tracks'
                : 'Play ${selectedTracks.length} Selected Tracks',
          ),
        ),
      ],
    );
  }
}
