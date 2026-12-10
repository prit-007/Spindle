import 'package:talker/talker.dart';

/// Thin, app-wide wrapper around [Talker].
///
/// Every user-facing activity (playback, navigation, settings, plugin, library
/// scan, error, ...) is logged through this single instance so the Logs page
/// shows one chronological feed of "small to big" activities.
///
/// The raw [Talker] is exposed so UI can read history, filter, and export.
final class AppLogger {
  AppLogger({Talker? talker}) : _talker = talker ?? Talker();

  final Talker _talker;

  /// Raw Talker instance — used by LogsView to read history / export / share.
  Talker get talker => _talker;

  /// All captured log/error/exception records, newest first.
  List<TalkerData> get history => List<TalkerData>.unmodifiable(
        _talker.history.reversed,
      );

  /// Count of records currently stored.
  int get count => _talker.history.length;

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
    _talker.log(message, logLevel: logLevel, exception: exception, stackTrace: stackTrace);
  }

  void debug(dynamic message, [Object? exception, StackTrace? stackTrace]) {
    _talker.debug(message, exception, stackTrace);
  }

  void info(dynamic message, [Object? exception, StackTrace? stackTrace]) {
    _talker.info(message, exception, stackTrace);
  }

  void warning(dynamic message, [Object? exception, StackTrace? stackTrace]) {
    _talker.warning(message, exception, stackTrace);
  }

  void error(dynamic message, [Object? exception, StackTrace? stackTrace]) {
    _talker.error(message, exception, stackTrace);
  }

  void verbose(dynamic message, [Object? exception, StackTrace? stackTrace]) {
    _talker.verbose(message, exception, stackTrace);
  }

  void critical(dynamic message, [Object? exception, StackTrace? stackTrace]) {
    _talker.critical(message, exception, stackTrace);
  }

  /// Handle a caught exception + stack trace and record it at error level.
  void handle(Object exception, [StackTrace? stackTrace, dynamic msg]) {
    _talker.handle(exception, stackTrace, msg);
  }
}
