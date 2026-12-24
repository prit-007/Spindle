import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/listening_charts_view.dart';
import 'package:app_ui/src/screens/listening_recap_view.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/listening_stats_share_dialog.dart';
import 'package:app_ui/src/widgets/studio_mood_painter.dart';

/// Listening Rewind screen — shows aggregate listening statistics and top
/// tracks/artists from persisted play history.
///
/// Data is sourced from [PlayerController.getListeningStats], which reads from
/// the play history repository (Drift SQLite) or falls back to in-memory
/// counters.
class ListeningRewindView extends StatefulWidget {
  const ListeningRewindView({required this.controller, super.key});

  final PlayerController controller;

  @override
  State<ListeningRewindView> createState() => _ListeningRewindViewState();
}

class _ListeningRewindViewState extends State<ListeningRewindView> {
  ListeningStats? _stats;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final stats = await widget.controller.getListeningStats();
      if (mounted) {
        setState(() => _stats = stats);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  /// Opens the share card dialog for the loaded stats.
  void _shareStats() {
    final stats = _stats;
    if (stats == null || !stats.hasHistory) return;
    ListeningStatsShareDialog.show(
      context,
      stats: stats,
      accentColor: context.theme.colors.primary,
      logger: widget.controller.logger,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;

    return FScaffold(
      header: FHeader.nested(
        title: const Text('Listening Rewind'),
        prefixes: [
          FHeaderAction.back(onPress: () => Navigator.of(context).maybePop()),
        ],
        suffixes: [
          if (_stats != null && _stats!.hasHistory)
            FButton.icon(
              key: const Key('listening_rewind_share_button'),
              variant: FButtonVariant.outline,
              size: FButtonSizeVariant.sm,
              onPress: _shareStats,
              child: const Icon(FLucideIcons.share2, size: 16),
            ),
        ],
      ),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Your listening habits at a glance.',
            style: TextStyle(fontSize: 14, color: colors.mutedForeground),
          ),
          const SizedBox(height: 24),

          // Loading / empty
          if (_loading) ...[
            const Center(
              child: Padding(
                padding: EdgeInsets.all(48),
                child: FCircularProgress(),
              ),
            ),
          ] else if (_stats == null || !_stats!.hasHistory) ...[
            GlassSurface(
              borderRadius: BorderRadius.circular(20),
              opacity: 0.72,
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    FLucideIcons.music2,
                    size: 48,
                    color: colors.mutedForeground,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No listening history yet.',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: colors.foreground,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Play some tracks to see your stats here.',
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.mutedForeground,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ] else ...[
            _TasteDeductionHero(
              stats: _stats!,
              trainedCount: widget.controller.aiTrainedEventCount,
              onOpenRecap: () {
                Navigator.of(context).push(
                  PageRouteBuilder<void>(
                    pageBuilder: (_, _, _) => ListeningRecapView(
                      stats: _stats!,
                      controller: widget.controller,
                    ),
                    transitionsBuilder: (_, animation, _, child) =>
                        FadeTransition(opacity: animation, child: child),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),

            ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                final prompt = widget.controller.activeCalibrationPrompt;
                if (prompt == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _TasteCalibrationCard(
                    prompt: prompt,
                    onSelect: widget.controller.answerCalibrationPrompt,
                    onDismiss: widget.controller.dismissCalibrationPrompt,
                  ),
                );
              },
            ),

            // Summary cards
            _SummaryCard(
              label: 'Total Plays',
              value: '${_stats!.totalPlays}',
              icon: FLucideIcons.playCircle,
              color: colors.primary,
            ),
            const SizedBox(height: 12),
            _SummaryCard(
              label: 'Total Time',
              value: '${_stats!.totalHours.toStringAsFixed(1)} h',
              icon: FLucideIcons.clock,
              color: colors.primary,
            ),
            const SizedBox(height: 12),
            _SummaryCard(
              label: 'Unique Tracks',
              value: '${_stats!.uniqueTracks}',
              icon: FLucideIcons.music,
              color: colors.primary,
            ),
            const SizedBox(height: 12),
            _SummaryCard(
              label: 'Unique Artists',
              value: '${_stats!.uniqueArtists}',
              icon: FLucideIcons.users,
              color: colors.primary,
            ),
            const SizedBox(height: 24),

            // Time-of-Day Rhythm
            if (_stats!.timeOfDayDurations.isNotEmpty) ...[
              const _SectionHeader(title: 'Time-of-Day Rhythm'),
              const SizedBox(height: 8),
              _TimeOfDayRhythmCard(durations: _stats!.timeOfDayDurations),
              const SizedBox(height: 24),
            ],

            // This Week's Most Heard
            if (_stats!.weeklyTopTracks.isNotEmpty) ...[
              const _SectionHeader(title: 'Most Heard This Week'),
              const SizedBox(height: 8),
              ..._stats!.weeklyTopTracks.take(5).toList().asMap().entries.map((
                entry,
              ) {
                final index = entry.key;
                final trackPlay = entry.value;
                return _StatTile(
                  rank: (index + 1).toString(),
                  title: trackPlay.track?.title ?? trackPlay.trackId,
                  subtitle:
                      '${trackPlay.track?.artist ?? 'Unknown Artist'} • ${trackPlay.totalDuration.inMinutes}m',
                  playCount: trackPlay.playCount,
                );
              }),
              const SizedBox(height: 24),
            ],

            // Top albums
            if (_stats!.topAlbums.isNotEmpty) ...[
              const _SectionHeader(title: 'Top Albums'),
              const SizedBox(height: 8),
              ..._stats!.topAlbums.asMap().entries.map((entry) {
                final index = entry.key;
                final albumPlay = entry.value;
                return _StatTile(
                  rank: (index + 1).toString(),
                  title: albumPlay.album,
                  subtitle:
                      '${albumPlay.artist} • ${albumPlay.totalDuration.inMinutes}m',
                  playCount: albumPlay.playCount,
                );
              }),
              const SizedBox(height: 24),
            ],

            // Top tracks
            if (_stats!.topTracks.isNotEmpty) ...[
              const _SectionHeader(title: 'Top Tracks'),
              const SizedBox(height: 8),
              ..._stats!.topTracks.asMap().entries.map((entry) {
                final index = entry.key;
                final trackPlay = entry.value;
                return _StatTile(
                  rank: (index + 1).toString(),
                  title: trackPlay.track?.title ?? trackPlay.trackId,
                  subtitle:
                      '${trackPlay.track?.artist ?? 'Unknown Artist'} • ${trackPlay.totalDuration.inMinutes}m',
                  playCount: trackPlay.playCount,
                );
              }),
              const SizedBox(height: 24),
            ],

            // Top artists
            if (_stats!.topArtists.isNotEmpty) ...[
              const _SectionHeader(title: 'Top Artists'),
              const SizedBox(height: 8),
              ..._stats!.topArtists.asMap().entries.map((entry) {
                final index = entry.key;
                final artistPlay = entry.value;
                return _StatTile(
                  rank: (index + 1).toString(),
                  title: artistPlay.artist,
                  subtitle:
                      '${artistPlay.playCount} plays • ${artistPlay.totalDuration.inMinutes}m listened',
                  playCount: artistPlay.playCount,
                );
              }),
              const SizedBox(height: 24),
            ],

            // Charts navigation tile (keeps Rewind uncluttered)
            FTile(
              key: const Key('open_listening_charts_tile'),
              prefix: Icon(
                FLucideIcons.barChart2,
                size: 18,
                color: colors.primary,
              ),
              title: const Text('Listening Charts'),
              subtitle: const Text('Daily, Weekly & Monthly activity curves'),
              suffix: const Icon(FLucideIcons.chevronRight, size: 16),
              onPress: () {
                Navigator.of(context).push(
                  PageRouteBuilder<void>(
                    pageBuilder: (_, _, _) => ListeningChartsView(
                      stats: _stats!,
                      accentColor: widget.controller.activeAccentColor(
                        colors.primary,
                      ),
                    ),
                    transitionsBuilder: (_, animation, _, child) =>
                        FadeTransition(opacity: animation, child: child),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Small stat summary card.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return GlassSurface(
      borderRadius: BorderRadius.circular(16),
      opacity: 0.72,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: colors.mutedForeground),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.foreground,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Single stat row with rank, title, subtitle, and play count.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.rank,
    required this.title,
    required this.subtitle,
    required this.playCount,
  });

  final String rank;
  final String title;
  final String subtitle;
  final int playCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                rank,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.foreground,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: colors.mutedForeground),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            '${playCount}x',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Section header for stats sections.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Row(
      children: [
        Expanded(child: FDivider()),
        const SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: colors.mutedForeground,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: FDivider()),
      ],
    );
  }
}

class _TasteDeductionHero extends StatelessWidget {
  const _TasteDeductionHero({
    required this.stats,
    required this.trainedCount,
    required this.onOpenRecap,
  });

  final ListeningStats stats;
  final int trainedCount;
  final VoidCallback onOpenRecap;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    String peakWindow = 'Balanced';
    var peakDuration = Duration.zero;
    for (final entry in stats.timeOfDayDurations.entries) {
      if (entry.value > peakDuration) {
        peakDuration = entry.value;
        peakWindow = entry.key;
      }
    }
    final topArtist = stats.topArtists.isNotEmpty
        ? stats.topArtists.first.artist
        : 'Exploring';

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF13151A),
          border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: StudioMoodWavePainter(
                  accent: colors.primary,
                  seed: stats.totalPlays,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TASTE INTELLIGENCE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'You gravitate toward $topArtist during $peakWindow sessions.',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: colors.foreground,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _PillBadge(label: 'Peak: $peakWindow'),
                      _PillBadge(
                        label: '${stats.weeklyDuration.inMinutes}m this week',
                      ),
                      _PillBadge(label: '$trainedCount AI signals'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FButton(
                    key: const Key('open_recap_story_btn'),
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    prefix: const Icon(FLucideIcons.play, size: 14),
                    onPress: onOpenRecap,
                    child: const Text('Play Your Recap'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF1B1E26),
        border: Border.all(color: const Color(0xFF242832)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: colors.mutedForeground,
          ),
        ),
      ),
    );
  }
}

class _TasteCalibrationCard extends StatelessWidget {
  const _TasteCalibrationCard({
    required this.prompt,
    required this.onSelect,
    required this.onDismiss,
  });

  final TasteCalibrationPrompt prompt;
  final void Function(TasteCalibrationOption option) onSelect;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return DecoratedBox(
      key: const Key('taste_calibration_card'),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1E26),
        border: Border.all(color: colors.primary.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(FLucideIcons.sparkles, size: 16, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    prompt.question,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: colors.foreground,
                    ),
                  ),
                ),
                FButton.icon(
                  variant: FButtonVariant.ghost,
                  onPress: onDismiss,
                  child: const Icon(FLucideIcons.x, size: 15),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              prompt.subtitle,
              style: TextStyle(fontSize: 12, color: colors.mutedForeground),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < prompt.options.length; i++)
                  FButton(
                    key: Key('taste_calibration_option_$i'),
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    variant: FButtonVariant.secondary,
                    onPress: () => onSelect(prompt.options[i]),
                    child: Text(prompt.options[i].label),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeOfDayRhythmCard extends StatelessWidget {
  const _TimeOfDayRhythmCard({required this.durations});

  final Map<String, Duration> durations;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    const order = ['Morning', 'Afternoon', 'Evening', 'Late Night'];
    var maxMs = 1;
    for (final d in durations.values) {
      if (d.inMilliseconds > maxMs) maxMs = d.inMilliseconds;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF13151A),
        border: Border.all(color: const Color(0xFF242832)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            for (final slot in order) ...[
              Builder(
                builder: (context) {
                  final d = durations[slot] ?? Duration.zero;
                  final ratio = (d.inMilliseconds / maxMs).clamp(0.0, 1.0);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 82,
                          child: Text(
                            slot,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.foreground,
                            ),
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: SizedBox(
                              height: 8,
                              child: Stack(
                                children: [
                                  const Positioned.fill(
                                    child: ColoredBox(color: Color(0xFF1B1E26)),
                                  ),
                                  FractionallySizedBox(
                                    widthFactor: ratio,
                                    child: ColoredBox(color: colors.primary),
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
                              fontSize: 11,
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
