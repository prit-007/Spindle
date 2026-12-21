import 'dart:ui' as ui;

import 'package:core_domain/core_domain.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus, XFile;

import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/widgets/ambient_backdrop.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

/// Editorial Lyrics-to-Card preview dialog rendered over the track's
/// [MeshBackdropPainter] gradient + cover art + signal badge.
///
/// Provides an "Export PNG" action that captures the card via [RepaintBoundary]
/// and shares it through the system share sheet.
class LyricsShareDialog extends StatelessWidget {
  LyricsShareDialog({
    required this.track,
    required this.lines,
    required this.accentColor,
    this.artworkUri,
    this.logger,
    super.key,
  });

  final Track track;
  final List<String> lines;
  final Color accentColor;
  final Uri? artworkUri;

  /// Optional sink for preview open/dismiss events.
  final AppLogger? logger;

  /// Repaint boundary for capturing the card as an image.
  final GlobalKey _cardKey = GlobalKey();

  static Future<void> show(
    BuildContext context, {
    required Track track,
    required List<String> lines,
    required Color accentColor,
    Uri? artworkUri,
    AppLogger? logger,
  }) {
    logger?.info('Lyrics: share card opened for "${track.title}"');
    return showFDialog<void>(
      context: context,
      builder: (context, style, animation) => LyricsShareDialog(
        track: track,
        lines: lines,
        accentColor: accentColor,
        artworkUri: artworkUri,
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
      name:
          '${track.title.replaceAll(RegExp(r'[^a-zA-Z0-9 ]'), '_')}_lyrics.png',
      mimeType: 'image/png',
    );

    logger?.info('Lyrics: share card exported as PNG for "${track.title}"');

    await SharePlus.instance.share(
      ShareParams(
        files: [xFile],
        text: '${track.title} — ${track.artist}\n\n${lines.take(2).join('\n')}',
        subject: 'Lyrics — ${track.title}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final screenHeight = MediaQuery.sizeOf(context).height;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: screenHeight * 0.90,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SingleChildScrollView(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: MeshBackdropPainter(
                        tint: accentColor,
                        baseColor: colors.background,
                        phase: 0.25,
                      ),
                    ),
                  ),
                  RepaintBoundary(
                    key: _cardKey,
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              TrackArtwork(
                                uri: artworkUri,
                                thumbnailUri: track.thumbnailUri,
                                size: 46,
                                borderRadius: 10,
                                colorSeed: track.album ?? track.artist,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      track.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      track.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.mutedForeground,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (track.format != null)
                                FBadge(
                                  variant: FBadgeVariant.secondary,
                                  child: Text(track.format!.toUpperCase()),
                                ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          for (final line in lines.take(4)) ...[
                            Text(
                              line,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                          const SizedBox(height: 14),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FButton(
                                  key: const Key('export_lyrics_png_btn'),
                                  size: FButtonSizeVariant.sm,
                                  mainAxisSize: MainAxisSize.min,
                                  variant: FButtonVariant.outline,
                                  prefix: const Icon(
                                    FLucideIcons.download,
                                    size: 14,
                                  ),
                                  onPress: () => _exportPng(context),
                                  child: const Text('Export PNG'),
                                ),
                                const SizedBox(width: 8),
                                FButton(
                                  key: const Key('close_lyrics_share_dialog'),
                                  size: FButtonSizeVariant.sm,
                                  mainAxisSize: MainAxisSize.min,
                                  variant: FButtonVariant.outline,
                                  onPress: () {
                                    logger?.info(
                                      'Lyrics: share card dismissed for "${track.title}"',
                                    );
                                    Navigator.of(context).pop();
                                  },
                                  child: const Text('Done'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
