import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:talker/talker.dart';

import 'package:app_ui/src/logging/log_redaction.dart';

/// Structured subsystem identifier for log records (P0.2).
enum LogKind {
  playback,
  queue,
  navigation,
  audio,
  lyrics,
  plugin,
  library,
  ai,
  lifecycle,
  error,
  general,
}

/// Thin, app-wide wrapper around [Talker].
///
/// Every user-facing activity (playback, navigation, settings, plugin, library
/// scan, error, ...) is logged through this single instance so the Logs page
/// shows one chronological feed of "small to big" activities.
///
/// The raw [Talker] is exposed so UI can read history, filter, and export.
final class AppLogger {
  AppLogger({Talker? talker, this.pluginHealthSummaryProvider})
    : _talker = talker ?? Talker();

  final Talker _talker;

  /// Optional callback returning an aggregate per-plugin health summary (P0.6).
  String Function()? pluginHealthSummaryProvider;

  /// Levels used when rendering the per-level summary, most severe first.
  static const List<LogLevel> levelOrder = <LogLevel>[
    LogLevel.critical,
    LogLevel.error,
    LogLevel.warning,
    LogLevel.info,
    LogLevel.verbose,
    LogLevel.debug,
  ];

  /// Raw Talker instance — used by LogsView to read history / export / share.
  Talker get talker => _talker;

  /// All captured log/error/exception records, newest first.
  List<TalkerData> get history => List<TalkerData>.unmodifiable(
        _talker.history.reversed,
      );

  /// Count of records currently stored.
  int get count => _talker.history.length;

  /// How many records exist per level.
  ///
  /// Every [LogLevel] is present, so callers can render a complete summary
  /// without special-casing missing keys.
  Map<LogLevel, int> get levelCounts {
    final counts = <LogLevel, int>{
      for (final level in LogLevel.values) level: 0,
    };
    for (final record in _talker.history) {
      final level = record.logLevel;
      if (level != null) {
        counts[level] = (counts[level] ?? 0) + 1;
      }
    }
    return Map<LogLevel, int>.unmodifiable(counts);
  }

  /// Clear every stored record.
  void clear() => _talker.cleanHistory();

  /// Enable / disable logging at runtime.
  set enabled(bool value) => _talker.settings.enabled = value;
  bool get enabled => _talker.settings.enabled;

  /// Maximum number of records kept in memory.
  ///
  /// [Talker.configure] is required (rather than assigning `settings`
  /// directly) so the history store picks up the new limit.
  set maxHistoryItems(int value) => _talker.configure(
        settings: _talker.settings.copyWith(maxHistoryItems: value),
      );

  /// Log a generic message.
  void log(dynamic message, {
    LogLevel logLevel = LogLevel.debug,
    Object? exception,
    StackTrace? stackTrace,
  }) {
    _talker.log(
      _redact(message),
      logLevel: logLevel,
      exception: exception,
      stackTrace: stackTrace,
    );
  }

  /// Log a message tagged with the subsystem it came from.
  ///
  /// The tag is stored on the record so exports and the Logs page can tell
  /// `playback` records apart from `navigation` ones.
  void tagged(
    String tag,
    dynamic message, {
    LogLevel logLevel = LogLevel.debug,
    Object? exception,
    StackTrace? stackTrace,
  }) {
    _talker.logCustom(
      TalkerLog(
        _redact(message),
        key: tag,
        logLevel: logLevel,
        exception: exception,
        stackTrace: stackTrace,
      ),
    );
  }

  /// Log a message tagged with a structured [LogKind] subsystem.
  void kind(
    LogKind kind,
    dynamic message, {
    LogLevel logLevel = LogLevel.info,
    Object? exception,
    StackTrace? stackTrace,
  }) {
    tagged(
      kind.name,
      message,
      logLevel: logLevel,
      exception: exception,
      stackTrace: stackTrace,
    );
  }

  /// Resolves the [LogKind] for a stored [TalkerData] record.
  static LogKind kindOf(TalkerData record) {
    final key = record.key;
    if (key != null) {
      for (final value in LogKind.values) {
        if (value.name == key) return value;
      }
    }
    return LogKind.general;
  }

  void debug(dynamic message, [Object? exception, StackTrace? stackTrace]) {
    _talker.debug(_redact(message), exception, stackTrace);
  }

  void info(dynamic message, [Object? exception, StackTrace? stackTrace]) {
    _talker.info(_redact(message), exception, stackTrace);
  }

  void warning(dynamic message, [Object? exception, StackTrace? stackTrace]) {
    _talker.warning(_redact(message), exception, stackTrace);
  }

  void error(dynamic message, [Object? exception, StackTrace? stackTrace]) {
    _talker.error(_redact(message), exception, stackTrace);
  }

  void verbose(dynamic message, [Object? exception, StackTrace? stackTrace]) {
    _talker.verbose(_redact(message), exception, stackTrace);
  }

  void critical(dynamic message, [Object? exception, StackTrace? stackTrace]) {
    _talker.critical(_redact(message), exception, stackTrace);
  }

  /// Handle a caught exception + stack trace and record it at error level.
  void handle(Object exception, [StackTrace? stackTrace, dynamic msg]) {
    _talker.handle(
      exception,
      stackTrace,
      msg == null ? null : _redact(msg),
    );
  }

  /// Renders a shareable plain-text log bundle.
  ///
  /// [records] follows the [history] convention (newest first) and is
  /// reversed so the bundle reads chronologically. When omitted, the complete
  /// history is exported. When [maxChars] is provided, oldest entries are
  /// dropped and replaced with `--- older events omitted ---` so the export
  /// stays within the character budget.
  ///
  /// Messages are redacted a second time here: exception and stack payloads
  /// are stored as objects and therefore cannot be scrubbed at ingest.
  String buildExportText({Iterable<TalkerData>? records, int? maxChars}) {
    final List<TalkerData> ordered = records == null
        ? _talker.history.toList(growable: false)
        : records.toList(growable: false).reversed.toList(growable: false);

    final pluginSummary = pluginHealthSummaryProvider?.call();
    final headerBuffer = StringBuffer()
      ..writeln('Music Player — Activity Logs')
      ..writeln('Exported: ${DateTime.now().toIso8601String()}')
      ..writeln('Platform: ${_platformLabel()}')
      ..writeln('Renderer: ${_rendererLabel()}')
      ..writeln('Records: ${ordered.length}')
      ..writeln('Levels: ${_formatLevelCounts(_countLevels(ordered))}')
      ..writeln(
        'Plugin Health: ${pluginSummary == null || pluginSummary.isEmpty ? 'none' : pluginSummary}',
      )
      ..writeln('=' * 40);
    final header = headerBuffer.toString();

    final entries = <String>[
      for (final record in ordered) _formatRecord(record),
    ];

    final fullBody = entries.join();
    if (maxChars == null || header.length + fullBody.length <= maxChars) {
      return '$header$fullBody';
    }

    const omittedNotice = '--- older events omitted ---\n';
    final budget = maxChars - header.length - omittedNotice.length;
    if (budget <= 0) {
      final combined = '$header$omittedNotice';
      return combined.length <= maxChars
          ? combined
          : combined.substring(0, maxChars);
    }

    final keptReversed = <String>[];
    var used = 0;
    for (var i = entries.length - 1; i >= 0; i--) {
      final entry = entries[i];
      if (used + entry.length > budget) {
        break;
      }
      keptReversed.add(entry);
      used += entry.length;
    }

    final kept = keptReversed.reversed.join();
    return '$header$omittedNotice$kept';
  }

  String _formatRecord(TalkerData record) {
    final buffer = StringBuffer();
    final level = record.logLevel?.name.toUpperCase() ?? 'LOG';
    final tag = record.key;
    buffer.writeln(
      '${record.time.toIso8601String()} [$level]'
      '${tag == null || tag.isEmpty ? '' : ' [$tag]'} '
      '${redactSecrets(record.message ?? '')}',
    );
    final exception = record.exception;
    if (exception != null) {
      buffer.writeln('  exception: ${redactSecrets(exception.toString())}');
    }
    final error = record.error;
    if (error != null) {
      buffer.writeln('  error: ${redactSecrets(error.toString())}');
    }
    final stackTrace = record.stackTrace;
    if (stackTrace != null) {
      buffer.writeln('  stack: ${redactSecrets(stackTrace.toString())}');
    }
    buffer.writeln('-');
    return buffer.toString();
  }

  String _redact(dynamic message) => redactSecrets(message.toString());

  static Map<LogLevel, int> _countLevels(Iterable<TalkerData> records) {
    final counts = <LogLevel, int>{};
    for (final record in records) {
      final level = record.logLevel;
      if (level != null) {
        counts[level] = (counts[level] ?? 0) + 1;
      }
    }
    return counts;
  }

  static String _formatLevelCounts(Map<LogLevel, int> counts) {
    final parts = <String>[];
    for (final level in levelOrder) {
      final count = counts[level] ?? 0;
      if (count > 0) {
        parts.add('${level.name.toUpperCase()} $count');
      }
    }
    return parts.isEmpty ? 'none' : parts.join(' · ');
  }

  static String _platformLabel() {
    try {
      return Platform.operatingSystem;
    } on Object {
      return 'unknown';
    }
  }

  static String _rendererLabel() {
    try {
      return ImageFilter.isShaderFilterSupported ? 'Impeller' : 'Skia';
    } on Object {
      return 'unknown';
    }
  }
}
