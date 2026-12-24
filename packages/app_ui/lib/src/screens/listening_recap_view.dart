import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/listening_stats_share_dialog.dart';
import 'package:app_ui/src/widgets/studio_mood_painter.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Full-screen, 5-slide interactive Recap story inspired by Spotify Wrapped
/// and YouTube Music Recap.
class ListeningRecapView extends StatefulWidget {
  const ListeningRecapView({
    required this.stats,
    required this.controller,
    super.key,
  });

  final ListeningStats stats;
  final PlayerController controller;

  @override
  State<ListeningRecapView> createState() => _ListeningRecapViewState();
}

class _ListeningRecapViewState extends State<ListeningRecapView> {
  static const int _slideCount = 5;
  late final PageController _pageController;
  int _pageIndex = 0;
  Uri? _topArtistPortrait;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _loadTopArtistImage();
  }

  Future<void> _loadTopArtistImage() async {
    final topArtist = widget.stats.topArtists.firstOrNull;
    if (topArtist == null) return;
    final uri = await widget.controller.fetchArtistImage(topArtist.artist);
    if (mounted && uri != null) {
      setState(() => _topArtistPortrait = uri);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    final clamped = index.clamp(0, _slideCount - 1);
    _pageController.animateToPage(
      clamped,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  String _peakWindow() {
    var best = 'Evening';
    var bestDur = Duration.zero;
    for (final e in widget.stats.timeOfDayDurations.entries) {
      if (e.value > bestDur) {
        bestDur = e.value;
        best = e.key;
      }
    }
    return best;
  }

  String _personaHeadline(String peak) {
    switch (peak) {
      case 'Morning':
        return 'Morning Acoustic Focus';
      case 'Afternoon':
        return 'Midday Momentum';
      case 'Evening':
        return 'Golden Hour Sessions';
      case 'Late Night':
        return 'Late Night Sonic Explorer';
      default:
        return 'Balanced Soundscape';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final accent = widget.controller.activeAccentColor(colors.primary);
    final pad = MediaQuery.paddingOf(context);
    final peak = _peakWindow();

    return ColoredBox(
      color: const Color(0xFF0A0B0E),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: StudioMoodWavePainter(
                accent: accent,
                seed: widget.stats.totalPlays + _pageIndex * 17,
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18 + pad.left * 0.25,
                14,
                18 + pad.right * 0.25,
                18,
              ),
              child: Column(
                children: [
                  // Story progress bars
                  Row(
                    children: [
                      for (var i = 0; i < _slideCount; i++) ...[
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: SizedBox(
                              height: 4,
                              child: ColoredBox(
                                color: i <= _pageIndex
                                    ? accent
                                    : const Color(0xFF242832),
                              ),
                            ),
                          ),
                        ),
                        if (i < _slideCount - 1) const SizedBox(width: 6),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Top bar
                  Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xFF1B1E26),
                          border: Border.all(color: const Color(0xFF242832)),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Text(
                            'SPINDLE RECAP',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      FButton.icon(
                        key: const Key('recap_close_btn'),
                        variant: FButtonVariant.ghost,
                        onPress: () => Navigator.of(context).pop(),
                        child: const Icon(FLucideIcons.x, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Slides
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      onPageChanged: (i) => setState(() => _pageIndex = i),
                      children: [
                        _RecapEraSlide(stats: widget.stats, accent: accent),
                        _RecapRhythmSlide(
                          stats: widget.stats,
                          peakWindow: peak,
                          persona: _personaHeadline(peak),
                          accent: accent,
                        ),
                        _RecapArtistSlide(
                          stats: widget.stats,
                          portraitUri: _topArtistPortrait,
                          accent: accent,
                          onStartArtistRadio: () {
                            final artist = widget.stats.topArtists.firstOrNull;
                            if (artist == null) return;
                            final seed = widget.controller.libraryTracks
                                .where(
                                  (t) =>
                                      MultiArtistParser.canonicalKey(
                                        t.artist,
                                      ) ==
                                      MultiArtistParser.canonicalKey(
                                        artist.artist,
                                      ),
                                )
                                .firstOrNull;
                            if (seed != null) {
                              widget.controller.startRadio(seed: seed);
                            }
                          },
                        ),
                        _RecapTopMediaSlide(
                          stats: widget.stats,
                          controller: widget.controller,
                          accent: accent,
                        ),
                        _RecapFingerprintSlide(
                          stats: widget.stats,
                          controller: widget.controller,
                          accent: accent,
                          onShare: () => ListeningStatsShareDialog.show(
                            context,
                            stats: widget.stats,
                            accentColor: accent,
                            logger: widget.controller.logger,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Bottom deck navigation
                  Row(
                    children: [
                      FButton(
                        key: const Key('recap_prev_btn'),
                        size: FButtonSizeVariant.sm,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.secondary,
                        onPress: _pageIndex > 0
                            ? () => _goTo(_pageIndex - 1)
                            : null,
                        prefix: const Icon(FLucideIcons.chevronLeft, size: 15),
                        child: const Text('Back'),
                      ),
                      const Spacer(),
                      Text(
                        '${_pageIndex + 1} / $_slideCount',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.mutedForeground,
                        ),
                      ),
                      const Spacer(),
                      FButton(
                        key: const Key('recap_next_btn'),
                        size: FButtonSizeVariant.sm,
                        mainAxisSize: MainAxisSize.min,
                        onPress: _pageIndex < _slideCount - 1
                            ? () => _goTo(_pageIndex + 1)
                            : () => Navigator.of(context).pop(),
                        suffix: Icon(
                          _pageIndex < _slideCount - 1
                              ? FLucideIcons.chevronRight
                              : FLucideIcons.check,
                          size: 15,
                        ),
                        child: Text(
                          _pageIndex < _slideCount - 1 ? 'Next' : 'Done',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecapEraSlide extends StatelessWidget {
  const _RecapEraSlide({required this.stats, required this.accent});

  final ListeningStats stats;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your Listening Era',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: accent,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${stats.totalDuration.inMinutes} minutes',
              style: TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w900,
                height: 1.05,
                color: colors.foreground,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${stats.totalHours.toStringAsFixed(1)} hours across ${stats.totalPlays} plays — including ${stats.weeklyDuration.inMinutes} minutes this week.',
              style: TextStyle(
                fontSize: 15,
                height: 1.4,
                color: colors.mutedForeground,
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _RecapStatPill(
                  label: '${stats.uniqueArtists} Artists',
                  accent: accent,
                ),
                _RecapStatPill(
                  label: '${stats.uniqueTracks} Tracks',
                  accent: accent,
                ),
                _RecapStatPill(
                  label: '${stats.topAlbums.length} Albums',
                  accent: accent,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecapRhythmSlide extends StatelessWidget {
  const _RecapRhythmSlide({
    required this.stats,
    required this.peakWindow,
    required this.persona,
    required this.accent,
  });

  final ListeningStats stats;
  final String peakWindow;
  final String persona;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    const order = ['Morning', 'Afternoon', 'Evening', 'Late Night'];
    var maxMs = 1;
    for (final d in stats.timeOfDayDurations.values) {
      if (d.inMilliseconds > maxMs) maxMs = d.inMilliseconds;
    }

    return Center(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your Sound Rhythm',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: accent,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              persona,
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                height: 1.1,
                color: colors.foreground,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Your peak listening window is $peakWindow.',
              style: TextStyle(fontSize: 14, color: colors.mutedForeground),
            ),
            const SizedBox(height: 24),
            for (final slot in order) ...[
              Builder(
                builder: (context) {
                  final d = stats.timeOfDayDurations[slot] ?? Duration.zero;
                  final ratio = (d.inMilliseconds / maxMs).clamp(0.0, 1.0);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 88,
                          child: Text(
                            slot,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colors.foreground,
                            ),
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: SizedBox(
                              height: 10,
                              child: Stack(
                                children: [
                                  const Positioned.fill(
                                    child: ColoredBox(color: Color(0xFF1B1E26)),
                                  ),
                                  FractionallySizedBox(
                                    widthFactor: ratio,
                                    child: ColoredBox(color: accent),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 44,
                          child: Text(
                            '${d.inMinutes}m',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.mutedForeground,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RecapArtistSlide extends StatelessWidget {
  const _RecapArtistSlide({
    required this.stats,
    required this.portraitUri,
    required this.accent,
    required this.onStartArtistRadio,
  });

  final ListeningStats stats;
  final Uri? portraitUri;
  final Color accent;
  final VoidCallback onStartArtistRadio;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final artist = stats.topArtists.firstOrNull;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          children: [
            Text(
              '#1 Artist Spotlight',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: accent,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: accent, width: 2),
              ),
              child: ClipOval(
                child: TrackArtwork(
                  uri: portraitUri,
                  thumbnailUri: portraitUri,
                  size: 132,
                  borderRadius: 66,
                  colorSeed: artist?.artist ?? 'Spindle',
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              artist?.artist ?? 'Your Library',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: colors.foreground,
              ),
            ),
            const SizedBox(height: 6),
            if (artist != null)
              Text(
                '${artist.playCount} plays • ${artist.totalDuration.inMinutes} minutes together',
                style: TextStyle(fontSize: 14, color: colors.mutedForeground),
              ),
            const SizedBox(height: 20),
            if (artist != null)
              FButton(
                key: const Key('recap_artist_radio_btn'),
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                prefix: const Icon(FLucideIcons.sparkles, size: 15),
                onPress: onStartArtistRadio,
                child: Text('Play ${artist.artist} Radio'),
              ),
          ],
        ),
      ),
    );
  }
}

class _RecapTopMediaSlide extends StatelessWidget {
  const _RecapTopMediaSlide({
    required this.stats,
    required this.controller,
    required this.accent,
  });

  final ListeningStats stats;
  final PlayerController controller;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final topAlbum = stats.topAlbums.firstOrNull;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Top Tracks & Album',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: accent,
              ),
            ),
            const SizedBox(height: 16),
            for (final (i, tp) in stats.topTracks.take(3).indexed) ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF13151A),
                  border: Border.all(color: const Color(0xFF242832)),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Text(
                        '0${i + 1}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (tp.track != null)
                        TrackArtwork(
                          uri: controller.resolvedArtworkUri(tp.track!),
                          thumbnailUri: controller.resolvedThumbnailUri(
                            tp.track!,
                          ),
                          size: 44,
                          borderRadius: 10,
                          colorSeed: tp.track!.title,
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tp.track?.title ?? tp.trackId,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: colors.foreground,
                              ),
                            ),
                            Text(
                              '${tp.track?.artist ?? 'Unknown'} • ${tp.playCount} plays',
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
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (topAlbum != null) ...[
              const SizedBox(height: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF1B1E26),
                  border: Border.all(color: accent.withValues(alpha: 0.45)),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      TrackArtwork(
                        uri: topAlbum.artworkUri,
                        thumbnailUri: topAlbum.artworkUri,
                        size: 52,
                        borderRadius: 12,
                        colorSeed: topAlbum.album,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '#1 ALBUM ON ROTATION',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                                color: accent,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              topAlbum.album,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: colors.foreground,
                              ),
                            ),
                            Text(
                              '${topAlbum.artist} • ${topAlbum.totalDuration.inMinutes}m',
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RecapFingerprintSlide extends StatelessWidget {
  const _RecapFingerprintSlide({
    required this.stats,
    required this.controller,
    required this.accent,
    required this.onShare,
  });

  final ListeningStats stats;
  final PlayerController controller;
  final Color accent;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          children: [
            Text(
              'Your Taste Fingerprint',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: accent,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '${controller.aiTrainedEventCount} AI Signals Learned',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                color: colors.foreground,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Every like, skip, time-of-day session, and artist rating sharpens your on-device radio without leaving your device.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: colors.mutedForeground,
              ),
            ),
            const SizedBox(height: 24),
            FButton(
              key: const Key('recap_share_btn'),
              mainAxisSize: MainAxisSize.min,
              prefix: const Icon(FLucideIcons.share2, size: 16),
              onPress: onShare,
              child: const Text('Share Your Recap'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecapStatPill extends StatelessWidget {
  const _RecapStatPill({required this.label, required this.accent});

  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF1B1E26),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.foreground,
          ),
        ),
      ),
    );
  }
}
