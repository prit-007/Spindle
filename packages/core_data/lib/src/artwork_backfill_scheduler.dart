import 'dart:async';

/// Runs [ArtworkThumbnailBackfill] outside the cold-start path.
///
/// Thumbnail generation decodes every missing cover, which is far too much
/// work for the first frame. Boot schedules one run a short delay later, and
/// rescans request another run; overlapping requests are coalesced so a burst
/// of library changes never spawns parallel decodes.
final class ArtworkBackfillScheduler {
  ArtworkBackfillScheduler({
    required Future<int> Function() runBackfill,
    this.defaultDelay = const Duration(milliseconds: 500),
    // ignore: prefer_initializing_formals
  }) : _runBackfill = runBackfill;

  final Future<int> Function() _runBackfill;

  /// Delay used by [schedule] when no explicit [schedule.after] is given.
  final Duration defaultDelay;

  Timer? _timer;
  bool _running = false;
  bool _rerun = false;
  bool _disposed = false;
  int _totalGenerated = 0;

  /// Number of thumbnails generated across all completed runs.
  int get totalGenerated => _totalGenerated;

  /// Whether a delayed run is waiting to start.
  bool get isScheduled => _timer?.isActive ?? false;

  /// Whether a backfill run is currently in progress.
  bool get isRunning => _running;

  /// Requests a run [after] a delay (defaults to [defaultDelay]).
  ///
  /// Calls made while a run is in progress queue exactly one follow-up run,
  /// so a scan that lands mid-backfill is not lost.
  void schedule({Duration? after}) {
    if (_disposed) return;
    if (_running) {
      _rerun = true;
      return;
    }
    if (_timer?.isActive ?? false) {
      return;
    }
    _timer = Timer(after ?? defaultDelay, () {
      _timer = null;
      unawaited(_run());
    });
  }

  /// Cancels any pending delay and runs immediately.
  Future<int> runNow() {
    _timer?.cancel();
    _timer = null;
    return _run();
  }

  Future<int> _run() async {
    if (_disposed) return 0;
    if (_running) {
      _rerun = true;
      return 0;
    }
    _running = true;
    var generated = 0;
    try {
      do {
        _rerun = false;
        try {
          generated += await _runBackfill();
        } on Object {
          // Backfill is best-effort: a single unreadable cover must not stop
          // the app from finishing startup.
        }
      } while (_rerun && !_disposed);
      _totalGenerated += generated;
      return generated;
    } finally {
      _running = false;
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
  }
}
