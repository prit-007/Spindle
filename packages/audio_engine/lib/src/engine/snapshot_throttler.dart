import 'dart:async';

import 'package:core_domain/core_domain.dart';

/// Rate-limits playback snapshots while keeping control actions responsive.
///
/// The first snapshot in a window is emitted immediately. Later snapshots are
/// coalesced and the latest one is flushed when the window closes. Calling
/// [add] with `immediate: true` bypasses the pending value, which is what
/// play/pause/seek need.
final class SnapshotThrottler {
  /// Creates a throttler with a 20 fps default window.
  SnapshotThrottler({this.interval = const Duration(milliseconds: 50)});

  /// Minimum time between coalesced snapshots.
  final Duration interval;

  final _controller = StreamController<PlaybackSnapshot>.broadcast(sync: true);
  PlaybackSnapshot? _pending;
  Timer? _timer;
  bool _disposed = false;

  /// Throttled snapshots.
  Stream<PlaybackSnapshot> get stream => _controller.stream;

  /// Adds [snapshot], emitting it immediately or coalescing it.
  void add(PlaybackSnapshot snapshot, {bool immediate = false}) {
    if (_disposed) {
      return;
    }
    if (immediate) {
      _timer?.cancel();
      _timer = null;
      _pending = null;
      _emit(snapshot);
      _timer = Timer(interval, _flush);
      return;
    }
    if (_timer == null) {
      _emit(snapshot);
      _timer = Timer(interval, _flush);
      return;
    }
    _pending = snapshot;
  }

  void _flush() {
    _timer = null;
    final pending = _pending;
    _pending = null;
    if (pending == null) {
      return;
    }
    _emit(pending);
    _timer = Timer(interval, _flush);
  }

  void _emit(PlaybackSnapshot snapshot) {
    if (!_controller.isClosed) {
      _controller.add(snapshot);
    }
  }

  /// Cancels any pending flush and closes [stream].
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _pending = null;
    await _controller.close();
  }
}
