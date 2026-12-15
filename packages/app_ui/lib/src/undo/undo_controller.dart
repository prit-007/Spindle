import 'dart:async';

import 'package:flutter/foundation.dart';

/// A single pending undoable action with a 4-second expiry window.
final class UndoEntry {
  UndoEntry({
    required this.label,
    required this.undo,
    required this.createdAt,
  });

  final String label;
  final FutureOr<void> Function() undo;
  final DateTime createdAt;
}

/// Manages a single active 4-second undo window.
///
/// Only the most recent action is undoable at a time: registering a new
/// action replaces and cancels the previous window.
final class UndoController extends ChangeNotifier {
  UndoController({
    this.window = const Duration(seconds: 4),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Duration window;
  final DateTime Function()? _clock;

  UndoEntry? _current;
  Timer? _timer;
  bool _disposed = false;

  UndoEntry? get current {
    final entry = _current;
    if (entry == null) return null;
    if (_clock!().difference(entry.createdAt) >= window) {
      _clear(notify: false);
      return null;
    }
    return entry;
  }

  bool get hasPendingUndo => current != null;

  void register({
    required String label,
    required FutureOr<void> Function() undo,
  }) {
    _timer?.cancel();
    _current = UndoEntry(
      label: label,
      undo: undo,
      createdAt: _clock!(),
    );
    _timer = Timer(window, () {
      _clear(notify: true);
    });
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<bool> undo() async {
    final entry = current;
    if (entry == null) return false;
    _clear(notify: true);
    await entry.undo();
    return true;
  }

  void dismiss() {
    if (_current == null) return;
    _clear(notify: true);
  }

  void _clear({required bool notify}) {
    _timer?.cancel();
    _timer = null;
    _current = null;
    if (notify && !_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _current = null;
    super.dispose();
  }
}
