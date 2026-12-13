import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/listening_stats_share_dialog.dart';

/// Listening Rewind screen — shows aggregate listening statistics and top
/// tracks/artists from persisted play history.
///
/// Data is sourced from [PlayerController.getListeningStats], which reads from
/// the play history repository (Drift SQLite) or falls back to in-memory
/// counters.
class ListeningRewindView extends StatefulWidget {
  const ListeningRewindView({
    required this.controller,
    super.key,
  });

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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header
        Row(
          children: [
            Expanded(
              child: Text(
                'Listening Rewind',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: colors.foreground,
                ),
              ),
            ),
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
        const SizedBox(height: 8),
        Text(
          'Your listening habits at a glance.',
          style: TextStyle(
            fontSize: 14,
            color: colors.mutedForeground,
          ),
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

          // Top tracks
          if (_stats!.topTracks.isNotEmpty) ...[
            _SectionHeader(title: 'Top Tracks'),
            const SizedBox(height: 8),
            ..._stats!.topTracks.asMap().entries.map((entry) {
              final index = entry.key;
              final trackPlay = entry.value;
              return _StatTile(
                rank: (index + 1).toString(),
                title: trackPlay.track?.title ?? trackPlay.trackId,
                subtitle: trackPlay.track?.artist ?? 'Unknown Artist',
                playCount: trackPlay.playCount,
              );
            }),
            const SizedBox(height: 24),
          ],

          // Top artists
          if (_stats!.topArtists.isNotEmpty) ...[
            _SectionHeader(title: 'Top Artists'),
            const SizedBox(height: 8),
            ..._stats!.topArtists.asMap().entries.map((entry) {
              final index = entry.key;
              final artistPlay = entry.value;
              return _StatTile(
                rank: (index + 1).toString(),
                title: artistPlay.artist,
                subtitle: '${artistPlay.playCount} plays',
                playCount: artistPlay.playCount,
              );
            }),
            const SizedBox(height: 24),
          ],

          // Recent activity
          _SectionHeader(title: 'Activity by Day'),
          const SizedBox(height: 8),
          _PlaysPerDayChart(stats: _stats!),
        ],
      ],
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
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.mutedForeground,
                  ),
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
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.mutedForeground,
                  ),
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
  const _SectionHeader({
    required this.title,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Row(
      children: [
        Expanded(
          child: FDivider(),
        ),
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
        Expanded(
          child: FDivider(),
        ),
      ],
    );
  }
}

/// Simple bar chart showing plays per day.
class _PlaysPerDayChart extends StatelessWidget {
  const _PlaysPerDayChart({
    required this.stats,
  });

  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final entries = stats.playsPerDay.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (entries.isEmpty) {
      return Text(
        'No recent activity.',
        style: TextStyle(
          fontSize: 13,
          color: colors.mutedForeground,
        ),
      );
    }
    final maxCount = entries.map((e) => e.value).reduce((a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in entries.take(7)) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                SizedBox(
                  width: 60,
                  child: Text(
                    _shortDate(entry.key),
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.mutedForeground,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final barWidth =
                          (entry.value / maxCount) * constraints.maxWidth;
                      return Stack(
                        children: [
                          Container(
                            height: 16,
                            decoration: BoxDecoration(
                              color: colors.border.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          Container(
                            width: barWidth.clamp(0, constraints.maxWidth),
                            height: 16,
                            decoration: BoxDecoration(
                              color: colors.primary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${entry.value}x',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.mutedForeground,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _shortDate(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length != 3) return isoDate;
    final month = int.tryParse(parts[1]) ?? 0;
    final day = int.tryParse(parts[2]) ?? 0;
    return '${_weekdayAbbrev(month, day)} $month/$day';
  }

  String _weekdayAbbrev(int month, int day) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final now = DateTime.now();
    final d = DateTime(now.year, month, day);
    return weekdays[d.weekday - 1];
  }
}
