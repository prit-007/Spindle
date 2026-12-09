import 'dart:convert';
import 'dart:math' as math;

/// Hybrid Logical Clock (HLC) timestamp for deterministic conflict-free
/// multi-device sync without a central coordinator.
final class HlcTimestamp implements Comparable<HlcTimestamp> {
  /// Creates an HLC timestamp.
  const HlcTimestamp({
    required this.wallMs,
    required this.counter,
    required this.nodeId,
  });

  /// Wall-clock milliseconds since epoch.
  final int wallMs;

  /// Logical counter for sub-millisecond ordering.
  final int counter;

  /// Stable device identifier.
  final String nodeId;

  /// Advances the local clock for a new local event at [physicalNowMs].
  HlcTimestamp tick(int physicalNowMs) {
    if (physicalNowMs > wallMs) {
      return HlcTimestamp(wallMs: physicalNowMs, counter: 0, nodeId: nodeId);
    }
    return HlcTimestamp(wallMs: wallMs, counter: counter + 1, nodeId: nodeId);
  }

  /// Merges a [remote] timestamp with the local clock at [physicalNowMs].
  HlcTimestamp receive(HlcTimestamp remote, int physicalNowMs) {
    final maxWall = math.max(physicalNowMs, math.max(wallMs, remote.wallMs));
    final int nextCounter;
    if (maxWall == wallMs && maxWall == remote.wallMs) {
      nextCounter = math.max(counter, remote.counter) + 1;
    } else if (maxWall == wallMs) {
      nextCounter = counter + 1;
    } else if (maxWall == remote.wallMs) {
      nextCounter = remote.counter + 1;
    } else {
      nextCounter = 0;
    }
    return HlcTimestamp(wallMs: maxWall, counter: nextCounter, nodeId: nodeId);
  }

  String serialize() => '$wallMs:$counter:$nodeId';

  static HlcTimestamp parse(String raw) {
    final first = raw.indexOf(':');
    final second = raw.indexOf(':', first + 1);
    return HlcTimestamp(
      wallMs: int.parse(raw.substring(0, first)),
      counter: int.parse(raw.substring(first + 1, second)),
      nodeId: raw.substring(second + 1),
    );
  }

  @override
  int compareTo(HlcTimestamp other) {
    if (wallMs != other.wallMs) return wallMs.compareTo(other.wallMs);
    if (counter != other.counter) return counter.compareTo(other.counter);
    return nodeId.compareTo(other.nodeId);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HlcTimestamp &&
          other.wallMs == wallMs &&
          other.counter == counter &&
          other.nodeId == nodeId;

  @override
  int get hashCode => Object.hash(wallMs, counter, nodeId);
}

/// Observed-Remove Set (OR-Set) CRDT supporting add-wins semantics across
/// offline-edited devices via append-only JSONL operation logs.
final class OrSet<T> {
  final Map<T, Set<String>> _adds = {};
  final Set<String> _tombstones = {};

  /// Adds [value] tagged with a unique [tag] (typically `hlc.serialize()`).
  void add(T value, String tag) {
    if (_tombstones.contains(tag)) return;
    _adds.putIfAbsent(value, () => <String>{}).add(tag);
  }

  /// Removes all currently observed tags for [value].
  void remove(T value) {
    final tags = _adds.remove(value);
    if (tags != null) {
      _tombstones.addAll(tags);
    }
  }

  /// Merges [other] OR-Set state deterministically.
  void merge(OrSet<T> other) {
    _tombstones.addAll(other._tombstones);
    for (final entry in other._adds.entries) {
      final target = _adds.putIfAbsent(entry.key, () => <String>{});
      for (final tag in entry.value) {
        if (!_tombstones.contains(tag)) {
          target.add(tag);
        }
      }
    }
    _adds.removeWhere((_, tags) {
      tags.removeAll(_tombstones);
      return tags.isEmpty;
    });
  }

  /// Current active elements in the set.
  Set<T> get elements => {
        for (final entry in _adds.entries)
          if (entry.value.isNotEmpty) entry.key,
      };

  /// Serializes this OR-Set state into a compact JSONL string for Syncthing/WebDAV.
  String toJsonLines(String Function(T value) encodeValue) {
    final buffer = StringBuffer();
    for (final entry in _adds.entries) {
      for (final tag in entry.value) {
        buffer.writeln(
          jsonEncode({'op': 'add', 'val': encodeValue(entry.key), 'tag': tag}),
        );
      }
    }
    for (final tag in _tombstones) {
      buffer.writeln(jsonEncode({'op': 'tomb', 'tag': tag}));
    }
    return buffer.toString();
  }

  /// Hydrates an [OrSet] from JSONL lines.
  static OrSet<T> fromJsonLines<T>(
    String jsonl,
    T Function(String raw) decodeValue,
  ) {
    final set = OrSet<T>();
    final pendingAdds = <(T, String)>[];
    for (final rawLine in jsonl.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final map = jsonDecode(line) as Map<String, dynamic>;
      final op = map['op']?.toString();
      final tag = map['tag']?.toString() ?? '';
      if (op == 'tomb') {
        set._tombstones.add(tag);
      } else if (op == 'add') {
        pendingAdds.add((decodeValue(map['val']?.toString() ?? ''), tag));
      }
    }
    for (final (val, tag) in pendingAdds) {
      set.add(val, tag);
    }
    return set;
  }
}
