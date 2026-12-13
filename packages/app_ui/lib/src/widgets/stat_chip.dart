import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Small stat chip shared by the Backup & Restore screen and the Listening
/// Rewind stats share card.
///
/// Renders an [icon] above a bold [value] and a muted [label]. The [dense]
/// variant uses tighter padding and smaller type for cards embedded in
/// dialogs.
class StatChip extends StatelessWidget {
  const StatChip({
    required this.label,
    required this.value,
    required this.icon,
    this.dense = false,
    super.key,
  });

  final String label;
  final String value;
  final IconData icon;

  /// Compact layout used inside dialog cards.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Container(
      padding: EdgeInsets.all(dense ? 12 : 16),
      decoration: BoxDecoration(
        color: colors.background.withValues(alpha: dense ? 0.5 : 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: colors.primary, size: 20),
          SizedBox(height: dense ? 6 : 8),
          Text(
            value,
            style: TextStyle(
              fontSize: dense ? 16 : 18,
              fontWeight: FontWeight.w700,
              color: colors.foreground,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: dense ? 10 : 11,
              color: colors.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }
}
