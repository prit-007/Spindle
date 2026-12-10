import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart' show FlutterExceptionHandler;
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/logging/app_logger.dart';

/// Global error boundary for the music player.
///
/// Catches Flutter framework errors and platform dispatch errors, records them
/// through [AppLogger], shows a non-dismissive popup, and redirects to the
/// Logs page — without crashing or closing the app.
final class AppErrorHandler {
  AppErrorHandler({
    required this.logger,
    this.navigatorKey,
  });

  final AppLogger logger;
  final GlobalKey<NavigatorState>? navigatorKey;

  FlutterExceptionHandler? _previousFlutterOnError;
  ErrorCallback? _previousPlatformOnError;
  bool _initialized = false;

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
      final message = 'Uncaught Flutter error'
          '${details.library != null ? ' in ${details.library}' : ''}';
      logger.handle(details.exception, details.stack, message);
      _showPopupAndNavigate(details.exception, details.stack, message);
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      final message = 'Uncaught platform error';
      logger.handle(error, stack, message);
      _showPopupAndNavigate(error, stack, message);
      return true; // handled — do not crash
    };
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

  /// Restore the global handlers that were in place before [init] ran.
  void dispose() {
    if (!_initialized) return;
    _initialized = false;
    FlutterError.onError = _previousFlutterOnError;
    PlatformDispatcher.instance.onError = _previousPlatformOnError;
    _previousFlutterOnError = null;
    _previousPlatformOnError = null;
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

/// Popup shown when a caught error occurs. Tapping "View Logs" opens the Logs
/// page; "Dismiss" just closes the popup. The app keeps running either way.
class _ErrorPopup extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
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
                      child: const Icon(
                        FLucideIcons.circleAlert,
                        size: 20,
                      ),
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
                          if (message != null && message!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              message!,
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
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  error,
                  maxLines: 3,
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
                        onPress: onDismiss,
                        child: const Text('Dismiss'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FButton(
                        size: FButtonSizeVariant.sm,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.primary,
                        onPress: onViewLogs,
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
    );
  }
}
