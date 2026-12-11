import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Vertical A-Z (or decade) quick-jump scrub rail with a floating glass loupe.
///
/// Uses a [ValueNotifier] for the active label so drag updates only repaint
/// the loupe and rail — the rest of the widget tree is not rebuilt on every
/// drag frame, preventing main-thread jank during scrubbing.
class AlphabetScrubRail extends StatefulWidget {
  const AlphabetScrubRail({
    required this.labels,
    required this.onSelectLabel,
    this.currentSection,
    super.key,
  });

  final List<String> labels;
  final ValueChanged<String> onSelectLabel;
  final String? currentSection;

  @override
  State<AlphabetScrubRail> createState() => _AlphabetScrubRailState();
}

class _AlphabetScrubRailState extends State<AlphabetScrubRail> {
  final _activeLabel = ValueNotifier<String?>(null);
  double _loupeY = 24;
  bool _focused = false;

  void _handleTouch(double dy, double height) {
    if (widget.labels.isEmpty || height <= 0) return;
    final idx = ((dy / height).clamp(0.0, 0.9999) * widget.labels.length)
        .floor()
        .clamp(0, widget.labels.length - 1);
    final label = widget.labels[idx];
    if (label != _activeLabel.value) {
      HapticFeedback.selectionClick();
      widget.onSelectLabel(label);
    }
    _activeLabel.value = label;
    _loupeY = dy.clamp(26.0, (height - 26.0).clamp(26.0, height));
  }

  @override
  void dispose() {
    _activeLabel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final highlighted = _activeLabel.value ?? widget.currentSection;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerRight,
          children: [
            // Loupe — repaints independently via ValueListenableBuilder
            AnimatedPositioned(
              duration: const Duration(milliseconds: 90),
              curve: Curves.easeOutCubic,
              right: 34,
              top: _loupeY - 26,
              child: IgnorePointer(
                child: ValueListenableBuilder<String?>(
                  valueListenable: _activeLabel,
                  builder: (_, active, _) {
                    final visible = active != null;
                    return AnimatedOpacity(
                      duration: const Duration(milliseconds: 140),
                      opacity: visible ? 1.0 : 0.0,
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 140),
                        curve: Curves.easeOutBack,
                        scale: visible ? 1.0 : 0.72,
                        child: Container(
                          key: visible
                              ? const Key('alphabet_scrub_loupe')
                              : null,
                          width: 52,
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(26),
                              topRight: Radius.circular(26),
                              bottomLeft: Radius.circular(26),
                              bottomRight: Radius.circular(6),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: colors.primary.withValues(alpha: 0.42),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Text(
                            active ?? '',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: colors.primaryForeground,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Focus(
              onFocusChange: (hasFocus) => setState(() => _focused = hasFocus),
              child: FFocusedOutline(
                focused: _focused,
                child: GestureDetector(
                  key: const Key('alphabet_scrub_rail'),
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: (d) =>
                      _handleTouch(d.localPosition.dy, height),
                  onVerticalDragUpdate: (d) =>
                      _handleTouch(d.localPosition.dy, height),
                  onVerticalDragEnd: (_) => _activeLabel.value = null,
                  onVerticalDragCancel: () => _activeLabel.value = null,
                  onTapDown: (d) => _handleTouch(d.localPosition.dy, height),
                  onTapUp: (_) => _activeLabel.value = null,
                  child: ValueListenableBuilder<String?>(
                    valueListenable: _activeLabel,
                    builder: (_, active, _) {
                      final scrubbing = active != null;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: scrubbing ? 24 : 20,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: colors.secondary.withValues(
                            alpha: scrubbing ? 0.88 : 0.55,
                          ),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: scrubbing
                                ? colors.primary.withValues(alpha: 0.5)
                                : colors.border.withValues(alpha: 0.4),
                          ),
                        ),
                        child: RepaintBoundary(
                          child: Column(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceEvenly,
                            children: [
                              for (final label in widget.labels)
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: AnimatedDefaultTextStyle(
                                      duration: const Duration(
                                          milliseconds: 120),
                                      style: TextStyle(
                                        fontSize:
                                            highlighted == label ? 11 : 9,
                                        fontWeight: highlighted == label
                                            ? FontWeight.w900
                                            : FontWeight.w600,
                                        color: highlighted == label
                                            ? colors.primary
                                            : colors.mutedForeground,
                                      ),
                                      child: Text(label),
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
              ),
            ),
          ],
        );
      },
    );
  }
}
