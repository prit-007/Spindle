import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:talker/talker.dart';

import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';

/// Personal Logs page. Accessible to anyone from Settings — no developer
/// tools required. Shows every logged activity (small to big), filterable by
/// level, with clear + export/share.
class LogsView extends StatefulWidget {
  const LogsView({
    required this.logger,
    super.key,
  });

  final AppLogger logger;

  @override
  State<LogsView> createState() => _LogsViewState();
}

class _LogsViewState extends State<LogsView> {
  LogLevel _filter = LogLevel.debug;

  static const _levels = <LogLevel>[
    LogLevel.debug,
    LogLevel.info,
    LogLevel.warning,
    LogLevel.error,
    LogLevel.critical,
  ];

  List<TalkerData> get _filtered {
    final all = widget.logger.history;
    if (_filter == LogLevel.debug) return all;
    return all.where((e) => e.logLevel == _filter).toList(growable: false);
  }

  Future<void> _exportAndShare() async {
    final records = _filtered;
    if (records.isEmpty) return;
    widget.logger.info('Logs: exporting ${records.length} record(s)');

    final buffer = StringBuffer();
    buffer.writeln('Music Player — Activity Logs');
    buffer.writeln('Exported: ${DateTime.now().toIso8601String()}');
    buffer.writeln('Total records: ${records.length}');
    buffer.writeln('=' * 40);
    for (final record in records) {
      buffer.writeln(
        '${record.time.toIso8601String()} '
        '[${record.logLevel}] ${record.message ?? ''}',
      );
      if (record.exception != null) {
        buffer.writeln('  exception: ${record.exception}');
      }
      if (record.stackTrace != null) {
        buffer.writeln('  stack: ${record.stackTrace}');
      }
      buffer.writeln('-');
    }

    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/music_player_logs_$stamp.txt');
    await file.writeAsString(buffer.toString(), flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'Music Player activity logs',
        title: 'Music Player activity logs',
      ),
    );
    widget.logger.info('Logs: export shared');
  }

  void _selectFilter(LogLevel level, String label) {
    widget.logger.info('Logs: filtered by $label');
    setState(() => _filter = level);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final records = _filtered;
    return GlassSurface(
      borderRadius: BorderRadius.circular(22),
      accentBorderColor: colors.primary,
      opacity: 0.8,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      child: ListView(
        children: [
          GlassSurface(
            key: const Key('logs_hero'),
            borderRadius: BorderRadius.circular(16),
            accentBorderColor: colors.primary,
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
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        FLucideIcons.fileText,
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
                            'Activity Logs',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: colors.foreground,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Everything the app does — playback, navigation, '
                            'settings, plugins, scans and errors.',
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
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _LevelChip(
                      key: const Key('logs_filter_all'),
                      label: 'All',
                      selected: _filter == LogLevel.debug,
                      onSelect: () => _selectFilter(LogLevel.debug, 'All'),
                    ),
                    for (final level in _levels.skip(1))
                      _LevelChip(
                        key: Key('logs_filter_${level.name}'),
                        label: level.name.toUpperCase(),
                        selected: _filter == level,
                        onSelect: () => _selectFilter(level, level.name.toUpperCase()),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (records.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      FLucideIcons.inbox,
                      size: 40,
                      color: colors.mutedForeground,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No logs yet',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.foreground,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Activities appear here as you use the app.',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            for (final record in records) _LogTile(record: record),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                const labelStyle = TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                );
                final clearButton = FButton(
                  key: const Key('logs_clear_button'),
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  variant: FButtonVariant.outline,
                  onPress: () {
                    widget.logger.info('Logs: cleared ${widget.logger.count} record(s)');
                    widget.logger.clear();
                    setState(() {});
                  },
                  child: const Text(
                    'Clear all',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: labelStyle,
                  ),
                );
                final exportButton = FButton(
                  key: const Key('logs_export_button'),
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  variant: FButtonVariant.primary,
                  onPress: _exportAndShare,
                  child: const Text(
                    'Export & share',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: labelStyle,
                  ),
                );
                if (constraints.maxWidth < 400) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      exportButton,
                      const SizedBox(height: 8),
                      clearButton,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: clearButton),
                    const SizedBox(width: 10),
                    Expanded(child: exportButton),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                '${records.length} record${records.length == 1 ? '' : 's'}',
                style: TextStyle(fontSize: 11, color: colors.mutedForeground),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({
    required this.label,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    return FButton(
      size: FButtonSizeVariant.xs,
      mainAxisSize: MainAxisSize.min,
      variant: selected ? FButtonVariant.primary : FButtonVariant.outline,
      onPress: onSelect,
      child: Text(
        label,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.record});

  final TalkerData record;

  Color _levelColor(BuildContext context) {
    switch (record.logLevel) {
      case LogLevel.critical:
      case LogLevel.error:
        return context.theme.colors.error;
      case LogLevel.warning:
        return const Color(0xFFF5A623);
      case LogLevel.info:
        return context.theme.colors.primary;
      case LogLevel.verbose:
      case LogLevel.debug:
        return context.theme.colors.mutedForeground;
      default:
        return context.theme.colors.mutedForeground;
    }
  }

  String _label(LogLevel? level) {
    switch (level) {
      case LogLevel.critical:
        return 'CRITICAL';
      case LogLevel.error:
        return 'ERROR';
      case LogLevel.warning:
        return 'WARNING';
      case LogLevel.info:
        return 'INFO';
      case LogLevel.verbose:
        return 'VERBOSE';
      case LogLevel.debug:
        return 'DEBUG';
      default:
        return 'LOG';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final level = record.logLevel ?? LogLevel.debug;
    final hasDetail = record.exception != null || record.stackTrace != null;
    return FTile(
      key: ValueKey(
        'log_${record.time.millisecondsSinceEpoch}_${record.hashCode}',
      ),
      prefix: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: _levelColor(context),
          shape: BoxShape.circle,
        ),
      ),
      title: Row(
        children: [
          FBadge(
            variant: level == LogLevel.error || level == LogLevel.critical
                ? FBadgeVariant.destructive
                : FBadgeVariant.outline,
            child: Text(
              _label(level),
              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _formatTime(record.time),
            style: TextStyle(fontSize: 11, color: colors.mutedForeground),
          ),
        ],
      ),
      subtitle: Text(
        record.message ?? '',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          color: colors.foreground,
          height: 1.3,
        ),
      ),
      suffix: hasDetail
          ? Icon(
              FLucideIcons.circleAlert,
              size: 16,
              color: colors.mutedForeground,
            )
          : null,
      onPress: hasDetail ? () => _showDetail(context) : null,
    );
  }

  void _showDetail(BuildContext context) {
    showFDialog<void>(
      context: context,
      builder: (_, style, _) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 420),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        'Log detail',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: context.theme.colors.foreground,
                        ),
                      ),
                      const Spacer(),
                      FButton(
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.outline,
                        onPress: () => Navigator.of(context).pop(),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Text(
                        '${record.message ?? ''}'
                        '${record.exception != null ? '\n\nException: ${record.exception}' : ''}'
                        '${record.stackTrace != null ? '\n\nStackTrace:\n${record.stackTrace}' : ''}',
                        style: const TextStyle(fontSize: 12, height: 1.4),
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

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    if (time.day == now.day &&
        time.month == now.month &&
        time.year == now.year) {
      final h = time.hour.toString().padLeft(2, '0');
      final m = time.minute.toString().padLeft(2, '0');
      final s = time.second.toString().padLeft(2, '0');
      return '$h:$m:$s';
    }
    final month = time.month.toString().padLeft(2, '0');
    final day = time.day.toString().padLeft(2, '0');
    return '${time.year}-$month-$day';
  }
}
