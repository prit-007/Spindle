import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'package:app_ui/src/logging/app_logger.dart';

/// Tracks rolling frame timings over a 2-second window and engages Lite mode
/// automatically when average frame duration exceeds 14ms for 3 seconds.
final class PerformanceMonitor extends ChangeNotifier {
  PerformanceMonitor({
    bool attachToScheduler = true,
    bool initialLiteMode = false,
    this.onLiteModeChanged,
    this.logger,
  }) : _liteMode = initialLiteMode,
       // ignore: prefer_initializing_formals
       _attachToScheduler = attachToScheduler {
    if (_attachToScheduler) {
      SchedulerBinding.instance.addTimingsCallback(_onTimings);
    }
  }

  static const Duration _window = Duration(seconds: 2);
  static const Duration _sustainedThreshold = Duration(seconds: 3);
  static const double _frameBudgetMs = 22.0;
  static const int _minSamplesForTrip = 12;

  final bool _attachToScheduler;
  final ValueChanged<bool>? onLiteModeChanged;

  /// Optional sink for Lite mode transitions.
  final AppLogger? logger;
  final Queue<({DateTime at, double totalMs})> _samples =
      Queue<({DateTime at, double totalMs})>();

  bool _liteMode;
  DateTime? _overBudgetSince;
  bool _disposed = false;

  bool get liteMode => _liteMode;

  void setLiteMode(bool enabled) {
    if (_liteMode == enabled) return;
    _liteMode = enabled;
    logger?.info('Performance: lite mode ${enabled ? 'on' : 'off'}');
    onLiteModeChanged?.call(enabled);
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _onTimings(List<FrameTiming> timings) {
    if (_disposed || _liteMode || timings.isEmpty) return;
    final now = DateTime.now();
    for (final timing in timings) {
      final totalMs = timing.totalSpan.inMicroseconds / 1000.0;
      _samples.add((at: now, totalMs: totalMs));
    }
    final cutoff = now.subtract(_window);
    while (_samples.isNotEmpty && _samples.first.at.isBefore(cutoff)) {
      _samples.removeFirst();
    }
    if (_samples.isEmpty) return;

    if (_samples.length < _minSamplesForTrip) {
      _overBudgetSince = null;
      return;
    }

    var sum = 0.0;
    for (final sample in _samples) {
      sum += sample.totalMs;
    }
    final avgMs = sum / _samples.length;
    if (avgMs > _frameBudgetMs) {
      _overBudgetSince ??= now;
      if (now.difference(_overBudgetSince!) >= _sustainedThreshold) {
        setLiteMode(true);
      }
    } else {
      _overBudgetSince = null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_attachToScheduler) {
      SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    }
    super.dispose();
  }
}
