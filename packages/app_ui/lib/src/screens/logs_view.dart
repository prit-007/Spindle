import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:talker_flutter/talker_flutter.dart';

import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/logging/log_redaction.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';

/// Personal Logs page. Accessible to anyone from Settings — no developer
/// tools required. Shows every logged activity (small to big), searchable and
/// filterable by level, with clear + export/share.
class LogsView extends StatefulWidget {
  const LogsView({required this.logger, super.key});

  final AppLogger logger;

  @override
  State<LogsView> createState() => _LogsViewState();
}

class _LogsViewState extends State<LogsView> {
  LogLevel _filter = LogLevel.debug;
  String _searchQuery = '';

  /// Owned by this state so the typed query survives rebuilds and is
  /// released when the page is disposed.
  final TextEditingController _searchController = TextEditingController();
  StreamSubscription<TalkerData>? _logSubscription;
  Timer? _throttleTimer;
  bool _pendingRefresh = false;

  @override
  void initState() {
    super.initState();
    _subscribeToLogs();
  }

  @override
  void didUpdateWidget(LogsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.logger.talker != widget.logger.talker) {
      unawaited(_logSubscription?.cancel());
      _subscribeToLogs();
    }
  }

  void _subscribeToLogs() {
    _logSubscription = widget.logger.talker.stream.listen((_) {
      if (!mounted) return;
      if (_throttleTimer == null) {
        setState(() {});
        _throttleTimer = Timer(const Duration(milliseconds: 250), () {
          _throttleTimer = null;
          if (!mounted || !_pendingRefresh) return;
          _pendingRefresh = false;
          setState(() {});
        });
      } else {
        _pendingRefresh = true;
      }
    });
  }

  static const _levels = <LogLevel>[
    LogLevel.debug,
    LogLevel.info,
    LogLevel.warning,
    LogLevel.error,
    LogLevel.critical,
  ];

  @override
  void dispose() {
    _copyAllTimer?.cancel();
    _throttleTimer?.cancel();
    unawaited(_logSubscription?.cancel());
    _searchController.dispose();
    super.dispose();
  }

  List<TalkerData> get _filtered {
    final all = widget.logger.history;
    var result = all;
    if (_filter != LogLevel.debug) {
      result = result
          .where((record) => record.logLevel == _filter)
          .toList(growable: false);
    }
    final query = _searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      result = result
          .where((record) => _matchesQuery(record, query))
          .toList(growable: false);
    }
    return result.toList(growable: false);
  }

  /// The search covers the message, the source tag and any error details so
  /// a failure can be found by the exception text it produced.
  static bool _matchesQuery(TalkerData record, String query) {
    final haystack = StringBuffer()
      ..write(record.message ?? '')
      ..write('\n')
      ..write(record.key ?? '')
      ..write('\n')
      ..write(record.exception?.toString() ?? '')
      ..write('\n')
      ..write(record.error?.toString() ?? '');
    return haystack.toString().toLowerCase().contains(query);
  }

  Future<void> _exportAndShare() async {
    final records = _filtered;
    if (records.isEmpty) return;
    widget.logger.info('Logs: exporting ${records.length} record(s)');

    final text = widget.logger.buildExportText(records: records);

    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/music_player_logs_$stamp.txt');
    await file.writeAsString(text, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'Music Player activity logs',
        title: 'Music Player activity logs',
      ),
    );
    widget.logger.info('Logs: export shared');
  }

  bool _copiedAll = false;
  Timer? _copyAllTimer;

  Future<void> _copyAll() async {
    final records = _filtered;
    if (records.isEmpty) return;
    final text = widget.logger.buildExportText(records: records);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _copyAllTimer?.cancel();
    setState(() => _copiedAll = true);
    _copyAllTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedAll = false);
    });
  }

  void _selectFilter(LogLevel level, String label) {
    widget.logger.info('Logs: filtered by $label');
    setState(() => _filter = level);
  }

  Future<void> _confirmClear() async {
    final confirmed = await showFDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (dialogContext, style, _) => _ClearLogsDialog(
        recordCount: widget.logger.count,
        onCancel: () => Navigator.of(dialogContext).pop(false),
        onConfirm: () => Navigator.of(dialogContext).pop(true),
      ),
    );
    if (!mounted || confirmed != true) return;
    widget.logger.info('Logs: cleared ${widget.logger.count} record(s)');
    widget.logger.clear();
    _searchController.clear();
    setState(() => _searchQuery = '');
  }

  @override
  Widget build(BuildContext context) {
    return _buildPage(context);
  }

  Widget _buildPage(BuildContext context) {
    final colors = context.theme.colors;
    final records = _filtered;
    final counts = widget.logger.levelCounts;
    final summaryLevels = AppLogger.levelOrder
        .where((level) => (counts[level] ?? 0) > 0)
        .toList(growable: false);

    return FScaffold(
      header: FHeader.nested(
        title: const Text('Diagnostics'),
        prefixes: [
          FHeaderAction.back(onPress: () => Navigator.of(context).maybePop()),
        ],
      ),
      child: GlassSurface(
        borderRadius: BorderRadius.circular(22),
        accentBorderColor: colors.primary,
        opacity: 0.8,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 12),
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
                        SizedBox(
                          width: double.infinity,
                          child: FTextField(
                            key: const Key('logs_search_field'),
                            control: FTextFieldControl.managed(
                              controller: _searchController,
                              onChange: (value) {
                                if (_searchQuery == value.text) return;
                                setState(() => _searchQuery = value.text);
                              },
                            ),
                            hint: 'Search logs',
                          ),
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
                              onSelect: () =>
                                  _selectFilter(LogLevel.debug, 'All'),
                            ),
                            for (final level in _levels.skip(1))
                              _LevelChip(
                                key: Key('logs_filter_${level.name}'),
                                label: level.name.toUpperCase(),
                                selected: _filter == level,
                                onSelect: () => _selectFilter(
                                  level,
                                  level.name.toUpperCase(),
                                ),
                              ),
                          ],
                        ),
                        if (summaryLevels.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final level in summaryLevels)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.card,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${level.name.toUpperCase()} ${counts[level]}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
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
                  else
                    for (final record in records) _LogTile(record: record),
                ],
              ),
            ),
            if (records.isNotEmpty)
              DecoratedBox(
                key: const Key('logs_action_bar'),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: colors.border.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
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
                              onPress: _confirmClear,
                              child: const Text(
                                'Clear all',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: labelStyle,
                              ),
                            );
                            final copyAllButton = FButton(
                              key: const Key('logs_copy_all_button'),
                              size: FButtonSizeVariant.sm,
                              mainAxisSize: MainAxisSize.min,
                              variant: FButtonVariant.outline,
                              prefix: Icon(
                                _copiedAll
                                    ? FLucideIcons.check
                                    : FLucideIcons.copy,
                                size: 13,
                              ),
                              onPress: () => unawaited(_copyAll()),
                              child: Text(
                                _copiedAll ? 'Copied' : 'Copy all',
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
                            if (constraints.maxWidth < 460) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  exportButton,
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(child: copyAllButton),
                                      const SizedBox(width: 8),
                                      Expanded(child: clearButton),
                                    ],
                                  ),
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(child: clearButton),
                                const SizedBox(width: 10),
                                Expanded(child: copyAllButton),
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
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.mutedForeground,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Confirmation shown before the whole history is discarded.
class _ClearLogsDialog extends StatelessWidget {
  const _ClearLogsDialog({
    required this.recordCount,
    required this.onCancel,
    required this.onConfirm,
  });

  final int recordCount;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Clear logs?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: colors.foreground,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'This will delete all $recordCount log record(s).',
                  style: TextStyle(fontSize: 13, color: colors.mutedForeground),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FButton(
                        key: const Key('logs_clear_cancel'),
                        size: FButtonSizeVariant.sm,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.outline,
                        onPress: onCancel,
                        child: const Text(
                          'Cancel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FButton(
                        key: const Key('logs_clear_confirm'),
                        size: FButtonSizeVariant.sm,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.destructive,
                        onPress: onConfirm,
                        child: const Text(
                          'Clear',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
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

class _LogTile extends StatefulWidget {
  const _LogTile({required this.record});

  final TalkerData record;

  @override
  State<_LogTile> createState() => _LogTileState();
}

class _LogTileState extends State<_LogTile> {
  bool _copied = false;
  Timer? _resetTimer;

  TalkerData get record => widget.record;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  String _formattedEntryText() {
    final parts = <String>[
      redactSecrets(record.message ?? ''),
      if (record.error != null)
        'Error: ${redactSecrets(record.error.toString())}',
      if (record.exception != null)
        'Exception: ${redactSecrets(record.exception.toString())}',
      if (record.stackTrace != null)
        'StackTrace:\n${redactSecrets(record.stackTrace.toString())}',
    ];
    return parts.join('\n\n');
  }

  Future<void> _copyEntry() async {
    await Clipboard.setData(ClipboardData(text: _formattedEntryText()));
    if (!mounted) return;
    _resetTimer?.cancel();
    setState(() => _copied = true);
    _resetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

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
    final hasDetail =
        record.error != null ||
        record.exception != null ||
        record.stackTrace != null;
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
        style: TextStyle(fontSize: 13, color: colors.foreground, height: 1.3),
      ),
      suffix: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FButton.icon(
            key: const Key('log_copy_btn'),
            size: FButtonSizeVariant.xs,
            variant: FButtonVariant.ghost,
            onPress: () => unawaited(_copyEntry()),
            child: Icon(
              _copied ? FLucideIcons.check : FLucideIcons.copy,
              size: 14,
              color: _copied ? colors.primary : colors.mutedForeground,
            ),
          ),
          if (hasDetail) ...[
            const SizedBox(width: 2),
            Icon(
              FLucideIcons.circleAlert,
              size: 16,
              color: colors.mutedForeground,
            ),
          ],
        ],
      ),
      onPress: hasDetail ? () => _showDetail(context) : null,
    );
  }

  void _showDetail(BuildContext context) {
    final text = _formattedEntryText();
    var copied = false;
    showFDialog<void>(
      context: context,
      builder: (dialogCtx, style, _) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final colors = ctx.theme.colors;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560, maxHeight: 420),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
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
                                color: colors.foreground,
                              ),
                            ),
                            const Spacer(),
                            FButton(
                              key: const Key('log_detail_copy_btn'),
                              size: FButtonSizeVariant.xs,
                              mainAxisSize: MainAxisSize.min,
                              variant: FButtonVariant.outline,
                              prefix: Icon(
                                copied ? FLucideIcons.check : FLucideIcons.copy,
                                size: 13,
                              ),
                              onPress: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: text),
                                );
                                if (ctx.mounted) {
                                  setDialogState(() => copied = true);
                                }
                              },
                              child: Text(copied ? 'Copied' : 'Copy'),
                            ),
                            const SizedBox(width: 8),
                            FButton(
                              size: FButtonSizeVariant.xs,
                              mainAxisSize: MainAxisSize.min,
                              variant: FButtonVariant.outline,
                              onPress: () => Navigator.of(dialogCtx).pop(),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          child: SingleChildScrollView(
                            child: Text(
                              text,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                fontFamily: 'monospace',
                              ),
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
        },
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
