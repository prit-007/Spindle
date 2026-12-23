import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart' show FlutterExceptionHandler;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/logging/log_redaction.dart';

/// Global error boundary for the music player.
///
/// Catches Flutter framework errors and platform dispatch errors, records them
/// through [AppLogger], shows a non-dismissive popup, and redirects to the
/// Logs page — without crashing or closing the app.
final class AppErrorHandler {
  AppErrorHandler({required this.logger, this.navigatorKey});

  final AppLogger logger;
  final GlobalKey<NavigatorState>? navigatorKey;

  /// Callback installed into [runGuarded] while an instance is active.
  ///
  /// It is static because a zone handler is global: the zone created in
  /// `main()` outlives any single widget. [dispose] only removes it when it
  /// still belongs to the instance being disposed.
  static void Function(Object error, StackTrace stack)? _zoneHandler;

  /// The instance-owned callback, used to detect ownership on [dispose].
  void Function(Object error, StackTrace stack)? _zoneCallback;

  FlutterExceptionHandler? _previousFlutterOnError;
  ErrorCallback? _previousPlatformOnError;
  bool _initialized = false;
  final Map<(Type, int), DateTime> _recentErrors = <(Type, int), DateTime>{};

  bool _shouldSuppressDuplicate(Object error) {
    final now = DateTime.now();
    _recentErrors.removeWhere(
      (_, at) => now.difference(at) >= const Duration(seconds: 1),
    );
    final key = (error.runtimeType, error.toString().hashCode);
    final previous = _recentErrors[key];
    if (previous != null &&
        now.difference(previous) < const Duration(seconds: 1)) {
      return true;
    }
    _recentErrors[key] = now;
    return false;
  }

  /// Wire FlutterError and PlatformDispatcher error handlers once at startup.
  ///
  /// The previous handlers are captured so [dispose] can restore them instead
  /// of clearing them — clearing would disable Flutter's own error reporting.
  void init() {
    if (_initialized) return;
    _initialized = true;
    _previousFlutterOnError = FlutterError.onError;
    _previousPlatformOnError = PlatformDispatcher.instance.onError;

    FlutterError.onError = (FlutterErrorDetails details) {
      if (_shouldSuppressDuplicate(details.exception)) return;
      final message =
          'Uncaught Flutter error'
          '${details.library != null ? ' in ${details.library}' : ''}';
      logger.handle(details.exception, details.stack, message);
      _showPopupAndNavigate(details.exception, details.stack, message);
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      if (_shouldSuppressDuplicate(error)) return true;
      final message = 'Uncaught platform error';
      logger.handle(error, stack, message);
      _showPopupAndNavigate(error, stack, message);
      return true; // handled — do not crash
    };

    _zoneCallback = (Object error, StackTrace stack) {
      if (_shouldSuppressDuplicate(error)) return;
      const message = 'Uncaught zone error';
      logger.handle(error, stack, message);
      _showPopupAndNavigate(error, stack, message);
    };
    _zoneHandler = _zoneCallback;
  }

  /// Call from any widget that has a [BuildContext] to surface an error.
  void report(
    BuildContext context, {
    required Object error,
    StackTrace? stackTrace,
    String? message,
  }) {
    logger.handle(error, stackTrace, message);
    _showPopupAndNavigate(error, stackTrace, message, context);
  }

  /// Runs [body] inside a zone so that any uncaught synchronous or async error
  /// is routed to the active [AppErrorHandler].
  ///
  /// Errors that escape the framework handlers — an async callback throwing, a
  /// future completing with an error — are recorded and surfaced like any
  /// other error instead of crashing the isolate.
  ///
  /// Returns the value produced by [body]. Safe to call before any handler has
  /// been installed: in that case an escaping error is forwarded to the
  /// enclosing zone rather than being swallowed.
  static T? runGuarded<T>(T Function() body) {
    final parentZone = Zone.current;
    return runZonedGuarded<T>(body, (Object error, StackTrace stack) {
      final handler = _zoneHandler;
      if (handler != null) {
        handler(error, stack);
      } else {
        parentZone.handleUncaughtError(error, stack);
      }
    });
  }

  /// Restore the global handlers that were in place before [init] ran.
  void dispose() {
    if (!_initialized) return;
    _initialized = false;
    FlutterError.onError = _previousFlutterOnError;
    PlatformDispatcher.instance.onError = _previousPlatformOnError;
    _previousFlutterOnError = null;
    _previousPlatformOnError = null;
    // Only release the zone handler when it is still ours; another handler
    // may have taken over in the meantime.
    if (identical(_zoneHandler, _zoneCallback)) {
      _zoneHandler = null;
    }
    _zoneCallback = null;
  }

  void _showPopupAndNavigate(
    Object error, [
    StackTrace? stackTrace,
    dynamic message,
    BuildContext? context,
  ]) {
    void showDialog() {
      final ctx = context ?? navigatorKey?.currentContext;
      if (ctx == null || !Navigator.of(ctx).mounted) return;
      unawaited(
        showFDialog<void>(
          context: ctx,
          useRootNavigator: true,
          barrierDismissible: false,
          builder: (_, style, _) => _ErrorPopup(
            error: error.toString(),
            stackTrace: stackTrace?.toString(),
            message: message?.toString(),
            onViewLogs: () {
              Navigator.of(ctx).pop();
              navigatorKey?.currentState?.pushNamed('/logs');
            },
            onDismiss: () => Navigator.of(ctx).pop(),
            style: style,
          ),
        ),
      );
    }

    // Schedule after the current frame so we're not mid-build during a frame
    // error, and so the navigator has a context available.
    if (context == null) {
      unawaited(Future.microtask(showDialog));
    } else {
      showDialog();
    }
  }
}

/// Popup shown when a caught error occurs. Lets the user copy the redacted
/// error + stack trace, view logs, or dismiss without crashing the app.
class _ErrorPopup extends StatefulWidget {
  const _ErrorPopup({
    required this.error,
    this.stackTrace,
    this.message,
    required this.onViewLogs,
    required this.onDismiss,
    required this.style,
  });

  final String error;
  final String? stackTrace;
  final String? message;
  final VoidCallback onViewLogs;
  final VoidCallback onDismiss;
  final FDialogStyle style;

  @override
  State<_ErrorPopup> createState() => _ErrorPopupState();
}

class _ErrorPopupState extends State<_ErrorPopup> {
  bool _copied = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  String _formattedText() {
    final parts = <String>[
      if (widget.message != null && widget.message!.isNotEmpty) widget.message!,
      widget.error,
      if (widget.stackTrace != null && widget.stackTrace!.isNotEmpty)
        'StackTrace:\n${widget.stackTrace!}',
    ];
    return redactSecrets(parts.join('\n\n'));
  }

  Future<void> _copyError() async {
    await Clipboard.setData(ClipboardData(text: _formattedText()));
    if (!mounted) return;
    _resetTimer?.cancel();
    setState(() => _copied = true);
    _resetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: colors.error.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(FLucideIcons.circleAlert, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Something went wrong',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: colors.foreground,
                              ),
                            ),
                            if (widget.message != null &&
                                widget.message!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                widget.message!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.mutedForeground,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FButton(
                        key: const Key('error_popup_copy_btn'),
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.outline,
                        prefix: Icon(
                          _copied ? FLucideIcons.check : FLucideIcons.copy,
                          size: 13,
                        ),
                        onPress: () => unawaited(_copyError()),
                        child: Text(_copied ? 'Copied' : 'Copy'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    redactSecrets(widget.error),
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.mutedForeground,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FButton(
                          size: FButtonSizeVariant.sm,
                          mainAxisSize: MainAxisSize.min,
                          variant: FButtonVariant.outline,
                          onPress: widget.onDismiss,
                          child: const Text('Dismiss'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FButton(
                          size: FButtonSizeVariant.sm,
                          mainAxisSize: MainAxisSize.min,
                          variant: FButtonVariant.primary,
                          onPress: widget.onViewLogs,
                          child: const Text('View Logs'),
                        ),
                      ),
                    ],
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
