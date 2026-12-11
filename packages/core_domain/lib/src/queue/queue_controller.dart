import 'dart:async';
import 'dart:math';

import '../models/queue.dart';
import '../models/track.dart';

/// Owns queue order, repeat, shuffle, and current-track transitions.
final class QueueController {
  /// Creates a controller.
  QueueController({
    List<Track> initialTracks = const [],
    int initialIndex = 0,
    RepeatMode repeatMode = RepeatMode.off,
    bool shuffle = false,
    Random? random,
  }) : _tracks = List<Track>.of(initialTracks),
       _random = random ?? Random() {
    _repeatMode = repeatMode;
    _shuffle = shuffle;
    _order = List<int>.generate(_tracks.length, (i) => i);
    _cursor = _tracks.isEmpty ? 0 : _clampIndex(initialIndex);
    if (_shuffle) {
      _reshuffleKeepingCurrent();
    }
  }

  final List<Track> _tracks;
  final Random _random;
  final StreamController<QueueSnapshot> _changes =
      StreamController<QueueSnapshot>.broadcast(sync: true);

  List<int> _order = const [];
  int _cursor = 0;
  RepeatMode _repeatMode = RepeatMode.off;
  bool _shuffle = false;
  bool _locked = false;

  /// Whether destructive queue mutations (clear / replace) are locked.
  bool get isLocked => _locked;

  /// Enables or disables the queue lock guard.
  void setLocked(bool value) {
    if (_locked == value) return;
    _locked = value;
    _emit();
  }

  /// Current immutable queue view.
  QueueSnapshot get snapshot => QueueSnapshot(
    tracks: List<Track>.unmodifiable([
      for (final index in _order) _tracks[index],
    ]),
    currentIndex: _tracks.isEmpty ? -1 : _cursor,
    repeatMode: _repeatMode,
    shuffleEnabled: _shuffle,
  );

  /// Broadcast stream of queue changes.
  Stream<QueueSnapshot> get changes => _changes.stream;

  /// Current track, when any.
  Track? get currentTrack {
    if (_tracks.isEmpty || _cursor < 0 || _cursor >= _order.length) {
      return null;
    }
    return _tracks[_order[_cursor]];
  }

  /// Replace the queue (ignored when [isLocked] is true and a queue is active).
  void setQueue(List<Track> tracks, {int startIndex = 0}) {
    if (_locked && _tracks.isNotEmpty) {
      return;
    }
    _tracks
      ..clear()
      ..addAll(tracks);
    _order = List<int>.generate(_tracks.length, (i) => i);
    _cursor = _tracks.isEmpty ? 0 : _clampIndex(startIndex);
    if (_shuffle) {
      _reshuffleKeepingCurrent();
    }
    _emit();
  }

  /// Restore a persisted queue exactly as saved.
  ///
  /// Unlike the constructor, this never reshuffles: the persisted order is
  /// already the playback order and must survive process death unchanged.
  void restore(
    List<Track> tracks, {
    int startIndex = 0,
    RepeatMode repeatMode = RepeatMode.off,
    bool shuffle = false,
  }) {
    _tracks
      ..clear()
      ..addAll(tracks);
    _order = List<int>.generate(_tracks.length, (i) => i);
    _cursor = _tracks.isEmpty ? 0 : _clampIndex(startIndex);
    _repeatMode = repeatMode;
    _shuffle = shuffle;
    _emit();
  }

  /// Select the track at display [index].
  Track? playAt(int index) {
    if (index < 0 || index >= _order.length) {
      return null;
    }
    _cursor = index;
    _emit();
    return currentTrack;
  }

  /// Move forward; automatic advance respects [RepeatMode.one].
  Track? advance({bool automatic = true}) {
    if (_tracks.isEmpty) {
      return null;
    }
    if (automatic && _repeatMode == RepeatMode.one) {
      return currentTrack;
    }
    if (_cursor < _order.length - 1) {
      _cursor++;
      _emit();
      return currentTrack;
    }
    if (_repeatMode == RepeatMode.all) {
      _cursor = 0;
      _emit();
      return currentTrack;
    }
    return null;
  }

  /// Move backward.
  Track? previous() {
    if (_tracks.isEmpty) {
      return null;
    }
    if (_cursor > 0) {
      _cursor--;
      _emit();
      return currentTrack;
    }
    if (_repeatMode == RepeatMode.all) {
      _cursor = _order.length - 1;
      _emit();
      return currentTrack;
    }
    return null;
  }

  /// Change repeat behaviour.
  void setRepeatMode(RepeatMode mode) {
    if (_repeatMode == mode) {
      return;
    }
    _repeatMode = mode;
    _emit();
  }

  /// Enable or disable shuffle.
  void setShuffle(bool enabled) {
    if (_shuffle == enabled) {
      return;
    }
    _shuffle = enabled;
    if (enabled) {
      _reshuffleKeepingCurrent();
    } else {
      final currentOriginal = _tracks.isEmpty ? null : _order[_cursor];
      _order = List<int>.generate(_tracks.length, (i) => i);
      _cursor = currentOriginal ?? 0;
    }
    _emit();
  }

  /// Insert [track] after the current track. Returns false when [track] is
  /// already queued (current or upcoming).
  bool addNext(Track track) {
    if (_trackIndexById(track.id) != null) {
      return false;
    }
    _tracks.add(track);
    final newOriginal = _tracks.length - 1;
    if (_order.isEmpty) {
      _order = <int>[newOriginal];
      _cursor = 0;
    } else {
      _order.insert(_cursor + 1, newOriginal);
    }
    _emit();
    return true;
  }

  /// Replace the track [oldId] with [replacement] in place.
  ///
  /// Returns false when [oldId] is not queued. If [replacement] is already
  /// queued elsewhere, that duplicate copy is dropped so ids stay unique.
  bool replaceTrack(String oldId, Track replacement) {
    final oldDisplay = _order.indexWhere((o) => _tracks[o].id == oldId);
    if (oldDisplay == -1) {
      return false;
    }
    final oldOriginal = _order[oldDisplay];

    int? dupDisplay;
    if (replacement.id != oldId) {
      final found = _order.indexWhere(
        (o) => o != oldOriginal && _tracks[o].id == replacement.id,
      );
      dupDisplay = found == -1 ? null : found;
    }

    // Mutate in place so the display position of [oldId] is preserved.
    _tracks[oldOriginal] = replacement;

    if (dupDisplay != null) {
      _order.removeAt(dupDisplay);
      if (_cursor == dupDisplay) {
        // Current track was the duplicate copy; it now lives at [oldDisplay].
        _cursor = oldDisplay > dupDisplay ? oldDisplay - 1 : oldDisplay;
      } else if (_cursor > dupDisplay) {
        _cursor--;
      }
      if (_order.isEmpty) {
        _cursor = 0;
      } else if (_cursor >= _order.length) {
        _cursor = _order.length - 1;
      }
    }

    _emit();
    return true;
  }

  /// Returns the display index of the queued track with [id], or null.
  int? _trackIndexById(String id) {
    final idx = _order.indexWhere((o) => _tracks[o].id == id);
    return idx == -1 ? null : idx;
  }

  /// Append [track] to the end. Returns false when [track] is already queued.
  bool addToEnd(Track track) {
    if (_trackIndexById(track.id) != null) {
      return false;
    }
    _tracks.add(track);
    _order.add(_tracks.length - 1);
    if (_order.length == 1) {
      _cursor = 0;
    }
    _emit();
    return true;
  }

  /// Insert [track] at display [index] (clamped to valid range).
  bool insertAt(int index, Track track) {
    if (_tracks.isEmpty) {
      return addToEnd(track);
    }
    final existing = _trackIndexById(track.id);
    if (existing != null) {
      final target = index.clamp(0, _order.length - 1);
      return move(existing, target);
    }
    _tracks.add(track);
    final insertAtIdx = index.clamp(0, _order.length);
    _order.insert(insertAtIdx, _tracks.length - 1);
    if (insertAtIdx <= _cursor) {
      _cursor++;
    }
    _emit();
    return true;
  }

  /// Insert [track] immediately after the current track (Play Next).
  bool insertNext(Track track) {
    if (_tracks.isEmpty) {
      return addToEnd(track);
    }
    final existing = _trackIndexById(track.id);
    if (existing != null) {
      if (existing == _cursor || existing == _cursor + 1) {
        return false;
      }
      final target = existing < _cursor ? _cursor : _cursor + 1;
      return move(existing, target);
    }
    _tracks.add(track);
    final insertAt = (_cursor + 1).clamp(0, _order.length);
    _order.insert(insertAt, _tracks.length - 1);
    _emit();
    return true;
  }

  /// Replace all tracks after the current cursor without interrupting playback.
  void replaceUpcoming(List<Track> upcoming) {
    if (_tracks.isEmpty || _cursor < 0 || _cursor >= _order.length) {
      setQueue(upcoming);
      return;
    }
    final kept = <Track>[
      for (var i = 0; i <= _cursor; i++) _tracks[_order[i]],
    ];
    final seenIds = <String>{for (final t in kept) t.id};
    for (final t in upcoming) {
      if (seenIds.add(t.id)) {
        kept.add(t);
      }
    }
    _tracks
      ..clear()
      ..addAll(kept);
    _order = List<int>.generate(_tracks.length, (i) => i);
    // Keep _cursor pointing to the same current track at the end of kept history.
    _emit();
  }

  /// Shuffle only the tracks after the current cursor.
  void shuffleUpcoming() {
    if (_cursor + 1 >= _order.length - 1) {
      return;
    }
    final head = _order.sublist(0, _cursor + 1);
    final tail = _order.sublist(_cursor + 1)..shuffle(_random);
    _order = <int>[...head, ...tail];
    _emit();
  }

  /// Clear all tracks after the current cursor (ignored when [isLocked]).
  void clearUpcoming() {
    if (_locked) {
      return;
    }
    if (_tracks.isEmpty || _cursor >= _order.length - 1) {
      return;
    }
    final kept = <Track>[
      for (var i = 0; i <= _cursor; i++) _tracks[_order[i]],
    ];
    _tracks
      ..clear()
      ..addAll(kept);
    _order = List<int>.generate(_tracks.length, (i) => i);
    _emit();
  }

  /// Remove the track at display [index], returning it.
  Track? removeAt(int index) {
    if (index < 0 || index >= _order.length) {
      return null;
    }
    final removedOriginal = _order.removeAt(index);
    final removed = _tracks.removeAt(removedOriginal);
    for (var i = 0; i < _order.length; i++) {
      if (_order[i] > removedOriginal) {
        _order[i] = _order[i] - 1;
      }
    }
    if (index < _cursor) {
      _cursor--;
    }
    if (_tracks.isEmpty) {
      _cursor = 0;
    } else if (_cursor >= _order.length) {
      _cursor = _order.length - 1;
    }
    _emit();
    return removed;
  }

  /// Move a track from [from] to [to] in display order.
  bool move(int from, int to) {
    if (from < 0 ||
        from >= _order.length ||
        to < 0 ||
        to >= _order.length ||
        from == to) {
      return false;
    }
    final currentOriginal = _order[_cursor];
    final movedOriginal = _order.removeAt(from);
    _order.insert(to, movedOriginal);
    _cursor = _order.indexOf(currentOriginal);
    _emit();
    return true;
  }

  /// Close the change stream.
  Future<void> close() => _changes.close();

  int _clampIndex(int index) {
    if (index < 0) {
      return 0;
    }
    if (index >= _tracks.length) {
      return _tracks.length - 1;
    }
    return index;
  }

  void _reshuffleKeepingCurrent() {
    if (_tracks.isEmpty) {
      return;
    }
    final currentOriginal = _order[_cursor];
    final rest = <int>[
      for (var i = 0; i < _tracks.length; i++)
        if (i != currentOriginal) i,
    ]..shuffle(_random);
    _order = <int>[currentOriginal, ...rest];
    _cursor = 0;
  }

  void _emit() {
    if (!_changes.isClosed) {
      _changes.add(snapshot);
    }
  }
}
