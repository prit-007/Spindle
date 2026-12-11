import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

/// Live Radio screen — manages and plays live stream tracks ([isLiveStream]).
///
/// Provides a list of configured live radio stations with play/pause controls,
/// stream metadata (format, bitrate, sample rate), and add/remove station
/// actions. Live stream tracks are identified by [Track.isLiveStream].
class RadioScreen extends StatefulWidget {
  const RadioScreen({
    required this.controller,
    super.key,
  });

  final PlayerController controller;

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final liveTracks = widget.controller.libraryTracks
            .where((t) => t.isLiveStream)
            .toList(growable: false);
        final colors = context.theme.colors;
        final currentTrack = widget.controller.currentTrack;
        final isCurrentLive = currentTrack != null && currentTrack.isLiveStream;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Header
            Text(
              'Live Radio',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: colors.foreground,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Stream live radio from your configured stations.',
              style: TextStyle(
                fontSize: 13,
                color: colors.mutedForeground,
              ),
            ),
            const SizedBox(height: 16),

            // Currently playing info
            if (currentTrack != null && currentTrack.isLiveStream) ...[
              _CurrentStreamCard(
                controller: widget.controller,
                track: currentTrack,
              ),
              const SizedBox(height: 16),
            ],

            // Station list
            Text(
              'Stations (${liveTracks.length})',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: colors.mutedForeground,
              ),
            ),
            const SizedBox(height: 8),

            if (liveTracks.isEmpty)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      FLucideIcons.radioOff,
                      size: 48,
                      color: colors.mutedForeground,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No live radio stations configured.',
                      style: TextStyle(
                        fontSize: 14,
                        color: colors.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Add tracks with isLiveStream enabled to your library '
                      'to use them as radio stations.',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.mutedForeground,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else
              ...liveTracks.map((track) => _StationTile(
                controller: widget.controller,
                track: track,
                isPlaying: isCurrentLive &&
                    currentTrack.id == track.id,
              )),

            const SizedBox(height: 24),

            // Info
            Text(
              'About Live Radio',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: colors.mutedForeground,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Live streams play continuously without a seekable position. '
              'Use the play/pause button to start or stop the stream. '
              'Station metadata (format, bitrate, sample rate) is shown '
              'when available from the track\'s indexed metadata.',
              style: TextStyle(
                fontSize: 12,
                color: colors.mutedForeground,
                height: 1.5,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Card showing the currently playing live stream.
class _CurrentStreamCard extends StatelessWidget {
  const _CurrentStreamCard({
    required this.controller,
    required this.track,
  });

  final PlayerController controller;
  final Track track;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final isPlaying = controller.isPlaying &&
        controller.currentTrack?.id == track.id;

    return GlassSurface(
      borderRadius: BorderRadius.circular(16),
      accentBorderColor: colors.primary.withValues(alpha: 0.3),
      opacity: 0.72,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  FLucideIcons.radio,
                  color: colors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: colors.foreground,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'LIVE STREAM',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FButton(
                key: const Key('radio_play_pause_btn'),
                size: FButtonSizeVariant.sm,
                variant: isPlaying ? FButtonVariant.destructive : FButtonVariant.primary,
                onPress: () {
                  if (isPlaying) {
                    unawaited(controller.togglePlay());
                  } else {
                    unawaited(controller.playTracks([track]));
                  }
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isPlaying ? FLucideIcons.stopCircle : FLucideIcons.playCircle,
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isPlaying ? 'Stop' : 'Play',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Stream metadata
          Row(
            children: [
              if (track.format != null)
                _StreamInfoChip(
                  label: track.format!.toUpperCase(),
                  color: colors.primary,
                ),
              if (track.bitrate != null)
                _StreamInfoChip(
                  label: '${track.bitrate} kbps',
                  color: colors.primary,
                ),
              if (track.sampleRate != null)
                _StreamInfoChip(
                  label: '${(track.sampleRate! / 1000).toStringAsFixed(track.sampleRate! % 1000 == 0 ? 0 : 1)} kHz',
                  color: colors.primary,
                ),
              if (track.duration > Duration.zero)
                _StreamInfoChip(
                  label: '${track.duration.inMinutes}:${track.duration.inSeconds.remainder(60).toString().padLeft(2, '0')}',
                  color: colors.primary,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Small info chip for stream metadata.
class _StreamInfoChip extends StatelessWidget {
  const _StreamInfoChip({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// Individual station tile in the radio list.
class _StationTile extends StatelessWidget {
  const _StationTile({
    required this.controller,
    required this.track,
    required this.isPlaying,
  });

  final PlayerController controller;
  final Track track;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;

    return FTile(
      key: Key('radio_station_${track.id}'),
      prefix: TrackArtwork(
        uri: track.artworkUri,
        size: 44,
        borderRadius: 8,
        active: isPlaying,
        colorSeed: track.album ?? track.artist,
      ),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: isPlaying ? colors.primary : colors.foreground,
        ),
      ),
      subtitle: track.artist.isNotEmpty
          ? Text(
              track.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: colors.mutedForeground,
              ),
            )
          : null,
      suffix: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (track.format != null)
            Text(
              track.format!.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: colors.mutedForeground,
              ),
            ),
          const SizedBox(width: 8),
          FButton(
            size: FButtonSizeVariant.xs,
            variant: isPlaying ? FButtonVariant.destructive : FButtonVariant.ghost,
            onPress: () {
              if (isPlaying) {
                unawaited(controller.togglePlay());
              } else {
                unawaited(controller.playTracks([track]));
              }
            },
            child: Icon(
              isPlaying ? FLucideIcons.stopCircle : FLucideIcons.playCircle,
              size: 14,
            ),
          ),
        ],
      ),
      selected: isPlaying,
      onPress: () {
        unawaited(controller.playTracks([track]));
      },
    );
  }
}
