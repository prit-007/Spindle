import 'dart:convert';
import 'dart:ui' as ui;

import 'package:core_domain/core_domain.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus, XFile;

import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/widgets/stat_chip.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';

/// Share dialog for [ListeningStats] — renders the stats card and exports it
/// as a high-DPI PNG via [RepaintBoundary] + [share_plus].
class ListeningStatsShareDialog extends StatelessWidget {
  ListeningStatsShareDialog({
    required this.stats,
    required this.accentColor,
    this.logger,
    super.key,
  });

  final ListeningStats stats;
  final Color accentColor;

  /// Optional sink for preview open/dismiss events.
  final AppLogger? logger;

  /// Repaint boundary for capturing the card as an image.
  final GlobalKey _cardKey = GlobalKey();

  static Future<void> show(
    BuildContext context, {
    required ListeningStats stats,
    required Color accentColor,
    AppLogger? logger,
  }) {
    logger?.info('Listening Rewind: share card opened');
    return showFDialog<void>(
      context: context,
      builder: (context, style, animation) => ListeningStatsShareDialog(
        stats: stats,
        accentColor: accentColor,
        logger: logger,
      ),
    );
  }

  /// Captures the card as a PNG and shares it via the system share sheet.
  Future<void> _exportPng(BuildContext context) async {
    final boundary =
        _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;

    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return;

    final bytes = byteData.buffer.asUint8List();
    final xFile = XFile.fromData(
      bytes,
      name: 'listening_rewind.png',
      mimeType: 'image/png',
    );

    logger?.info('Listening Rewind: share card exported as PNG');

    await SharePlus.instance.share(
      ShareParams(
        files: [xFile],
        text:
            'My Listening Rewind: ${stats.totalPlays} plays, ${stats.totalHours.toStringAsFixed(1)} hours, ${stats.uniqueTracks} tracks.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;

    return RepaintBoundary(
      key: _cardKey,
      child: GlassSurface(
        borderRadius: BorderRadius.circular(20),
        opacity: 0.92,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Listening Rewind',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: colors.foreground,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Shared from the music player',
              style: TextStyle(fontSize: 13, color: colors.mutedForeground),
            ),
            const SizedBox(height: 20),

            // Stat row
            Row(
              children: [
                Expanded(
                  child: StatChip(
                    dense: true,
                    label: 'Plays',
                    value: '${stats.totalPlays}',
                    icon: FLucideIcons.playCircle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StatChip(
                    dense: true,
                    label: 'Time',
                    value: '${stats.totalHours.toStringAsFixed(1)} h',
                    icon: FLucideIcons.clock,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StatChip(
                    dense: true,
                    label: 'Tracks',
                    value: '${stats.uniqueTracks}',
                    icon: FLucideIcons.music,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Top tracks
            if (stats.topTracks.isNotEmpty) ...[
              Text(
                'Top Tracks',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colors.foreground,
                ),
              ),
              const SizedBox(height: 8),
              ...stats.topTracks.take(5).toList().asMap().entries.map((entry) {
                final index = entry.key;
                final trackPlay = entry.value;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Text(
                        '${index + 1}.',
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.mutedForeground,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          trackPlay.track?.title ?? trackPlay.trackId,
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.foreground,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${trackPlay.playCount}x',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: accentColor,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 20),
            ],

            // Share buttons
            Row(
              children: [
                Expanded(
                  child: FButton(
                    key: const Key('listening_share_export_png'),
                    size: FButtonSizeVariant.sm,
                    variant: FButtonVariant.primary,
                    onPress: () => _exportPng(context),
                    child: const Text('Export PNG'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FButton(
                    key: const Key('stats_export_csv_btn'),
                    size: FButtonSizeVariant.sm,
                    variant: FButtonVariant.outline,
                    onPress: () async {
                      final csv = ListeningStatsCsvExporter.export([
                        MonthlyListeningRow(
                          month: 'Total',
                          playCount: stats.totalPlays,
                          listeningMinutes: stats.totalDuration.inMinutes,
                        ),
                      ]);
                      final xFile = XFile.fromData(
                        utf8.encode(csv),
                        name: 'listening_stats.csv',
                        mimeType: 'text/csv',
                      );
                      await SharePlus.instance.share(
                        ShareParams(
                          files: [xFile],
                          text: 'Listening Stats CSV',
                        ),
                      );
                    },
                    child: const Text('Export CSV'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
