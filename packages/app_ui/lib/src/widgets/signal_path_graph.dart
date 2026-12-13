import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// A single DSP/hardware stage in [SignalPathGraph].
final class SignalPathNode {
  const SignalPathNode({
    required this.label,
    required this.detail,
    required this.active,
  });

  final String label;
  final String detail;
  final bool active;
}

/// Interactive horizontal signal-path node diagram for the X-Ray sheet.
class SignalPathGraph extends StatelessWidget {
  const SignalPathGraph({
    required this.nodes,
    required this.accentColor,
    super.key,
  });

  final List<SignalPathNode> nodes;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: colors.secondary.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 36,
            child: CustomPaint(
              painter: _SignalPathPainter(
                nodes: nodes,
                accentColor: accentColor,
                mutedColor: colors.border,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final node in nodes)
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        node.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: node.active
                              ? accentColor
                              : colors.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        node.detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 9,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SignalPathPainter extends CustomPainter {
  const _SignalPathPainter({
    required this.nodes,
    required this.accentColor,
    required this.mutedColor,
  });

  final List<SignalPathNode> nodes;
  final Color accentColor;
  final Color mutedColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (nodes.isEmpty || size.isEmpty) return;
    final count = nodes.length;
    final step = size.width / count;
    final cy = size.height / 2;

    for (var i = 0; i < count; i++) {
      final cx = step * (i + 0.5);
      final node = nodes[i];
      if (i < count - 1) {
        final nextCx = step * (i + 1.5);
        final lineActive = node.active && nodes[i + 1].active;
        canvas.drawLine(
          Offset(cx, cy),
          Offset(nextCx, cy),
          Paint()
            ..color = lineActive
                ? accentColor.withValues(alpha: 0.7)
                : mutedColor
            ..strokeWidth = 2.0,
        );
      }

      if (node.active) {
        canvas.drawCircle(
          Offset(cx, cy),
          10,
          Paint()..color = accentColor.withValues(alpha: 0.22),
        );
      }
      canvas.drawCircle(
        Offset(cx, cy),
        5.5,
        Paint()..color = node.active ? accentColor : mutedColor,
      );
      canvas.drawCircle(
        Offset(cx, cy),
        2.0,
        Paint()..color = const Color(0xFFFFFFFF),
      );
    }
  }

  @override
  bool shouldRepaint(_SignalPathPainter oldDelegate) =>
      nodes != oldDelegate.nodes ||
      accentColor != oldDelegate.accentColor ||
      mutedColor != oldDelegate.mutedColor;
}
