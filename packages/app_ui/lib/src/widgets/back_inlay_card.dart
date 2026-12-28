import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Authentic liner-notes rear insert rendered inside the flipped jewel case.
class BackInlayCard extends StatelessWidget {
  const BackInlayCard({
    required this.track,
    required this.accentColor,
    required this.queueTotal,
    this.queueIndex,
    this.composer,
    this.lyricist,
    this.signalPathSummary = 'Source -> libmpv -> EQ -> Output',
    this.personalNote,
    this.onEditPersonalNote,
    this.onStartSimilarRadio,
    this.signalPathWidget,
    this.onOpenEq,
    this.onOpenXRay,
    this.onOpenVersions,
    this.onShareCard,
    super.key,
  });

  final Track track;
  final Color accentColor;
  final int queueTotal;
  final int? queueIndex;
  final String? composer;
  final String? lyricist;
  final String signalPathSummary;
  final String? personalNote;
  final VoidCallback? onEditPersonalNote;
  final VoidCallback? onStartSimilarRadio;
  final Widget? signalPathWidget;
  final VoidCallback? onOpenEq;
  final VoidCallback? onOpenXRay;
  final VoidCallback? onOpenVersions;
  final VoidCallback? onShareCard;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final formatLabel = (track.format ?? 'AUDIO').toUpperCase();
    final srLabel = track.sampleRate != null
        ? '${(track.sampleRate! / 1000).toStringAsFixed(1)} kHz'
        : '48.0 kHz';
    final trackPos = track.trackNumber ?? ((queueIndex ?? 0) + 1);
    final trackFraction =
        '${trackPos.toString().padLeft(2, '0')} / ${queueTotal.clamp(1, 999).toString().padLeft(2, '0')}';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF12141A),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: const Color(0xFFFFFFFF).withValues(alpha: 0.22),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top audiophile stamp bar
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1D25),
                  border: Border.all(color: accentColor.withValues(alpha: 0.4)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'DIGITAL MASTER',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                            color: accentColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$formatLabel • $srLabel • STEREO',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: colors.foreground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Editorial credits grid
              Wrap(
                spacing: 14,
                runSpacing: 8,
                children: [
                  _CreditCell(
                    label: 'ARTIST(S)',
                    value: track.artist.isNotEmpty
                        ? track.artist
                        : 'Unknown Artist',
                  ),
                  _CreditCell(
                    label: 'ALBUM',
                    value: (track.album?.isNotEmpty ?? false)
                        ? track.album!
                        : 'Single Release',
                  ),
                  _CreditCell(
                    label: 'COMPOSER',
                    value: composer ?? track.artist,
                  ),
                  _CreditCell(label: 'LYRICIST', value: lyricist ?? '—'),
                  _CreditCell(
                    label: 'YEAR',
                    value: track.year?.toString() ?? '—',
                  ),
                  _CreditCell(label: 'TRACK', value: trackFraction),
                  _CreditCell(
                    label: 'SOURCE / LABEL',
                    value: track.sourceId.toUpperCase(),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Compact inline hairline signal-path strip
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: const Color(0xFFFFFFFF).withValues(alpha: 0.14),
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Icon(FLucideIcons.activity, size: 12, color: accentColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          signalPathSummary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: colors.mutedForeground,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Quick action stamp pills
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (onOpenEq != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: FButton(
                        key: const Key('inlay_eq_btn'),
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.secondary,
                        onPress: onOpenEq,
                        child: const Text('EQ & DSP'),
                      ),
                    ),
                  if (onOpenXRay != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: FButton(
                        key: const Key('inlay_xray_btn'),
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.secondary,
                        onPress: onOpenXRay,
                        child: const Text('X-Ray'),
                      ),
                    ),
                  if (onOpenVersions != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: FButton(
                        key: const Key('inlay_versions_btn'),
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.secondary,
                        onPress: onOpenVersions,
                        child: const Text('Versions'),
                      ),
                    ),
                  if (onShareCard != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: FButton(
                        key: const Key('inlay_share_btn'),
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.outline,
                        onPress: onShareCard,
                        child: const Text('Share Card'),
                      ),
                    ),
                ],
              ),
              if (personalNote != null || onEditPersonalNote != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        personalNote != null && personalNote!.isNotEmpty
                            ? 'LINER NOTE: "$personalNote"'
                            : 'LINER NOTE: None yet',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ),
                    if (onEditPersonalNote != null)
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: FButton(
                            key: const Key('inlay_edit_note_btn'),
                            size: FButtonSizeVariant.xs,
                            mainAxisSize: MainAxisSize.min,
                            variant: FButtonVariant.ghost,
                            onPress: onEditPersonalNote,
                            child: const Text('Edit Note'),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (signalPathWidget != null) ...[
                const SizedBox(height: 10),
                Text(
                  'AI SONIC INTELLIGENCE',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: accentColor,
                  ),
                ),
                const SizedBox(height: 6),
                LayoutBuilder(
                  builder: (context, box) {
                    if (box.maxWidth < 400) {
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: SizedBox(width: 400, child: signalPathWidget!),
                      );
                    }
                    return signalPathWidget!;
                  },
                ),
                if (onStartSimilarRadio != null) ...[
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: FButton(
                      key: const Key('now_playing_similar_radio_button'),
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      variant: FButtonVariant.outline,
                      onPress: onStartSimilarRadio,
                      child: const Text('Similar Radio'),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CreditCell extends StatelessWidget {
  const _CreditCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return SizedBox(
      width: 112,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              color: colors.mutedForeground,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.foreground,
            ),
          ),
        ],
      ),
    );
  }
}
