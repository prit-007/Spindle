/// An active refcounted lease on a cached value (P2.3).
///
/// Readers must call [release] when done so cleared/evicted entries can be
/// reclaimed once no readers remain attached.
final class LeaseHandle<V> {
  LeaseHandle._(this.value, void Function() onRelease) : _onRelease = onRelease;

  final V value;
  final void Function() _onRelease;
  bool _released = false;

  /// Releases this reader's lease. Idempotent.
  void release() {
    if (_released) return;
    _released = true;
    _onRelease();
  }
}

final class _LeaseEntry<V> {
  _LeaseEntry(this.value, {this.onEvict});

  final V value;
  final void Function(V)? onEvict;
  int refCount = 0;
  bool invalidated = false;
  bool evicted = false;

  void maybeEvict() {
    if (invalidated && refCount <= 0 && !evicted) {
      evicted = true;
      onEvict?.call(value);
    }
  }
}

/// Lease-based cache that decouples lookup visibility from active reader
/// lifetimes (P2.3).
///
/// Calling [clear] or [remove] removes keys from future lookups immediately,
/// but defers invoking `onEvict` for any entry with active [LeaseHandle]s
/// until every reader calls [LeaseHandle.release].
final class LeaseCache<K, V> {
  final Map<K, _LeaseEntry<V>> _entries = <K, _LeaseEntry<V>>{};

  /// Stores [value] under [key], invalidating any previous entry at [key].
  void put(K key, V value, {void Function(V)? onEvict}) {
    remove(key);
    _entries[key] = _LeaseEntry<V>(value, onEvict: onEvict);
  }

  /// Acquires a [LeaseHandle] for [key], or `null` if not present.
  LeaseHandle<V>? acquire(K key) {
    final entry = _entries[key];
    if (entry == null || entry.invalidated) return null;
    entry.refCount++;
    return LeaseHandle<V>._(entry.value, () {
      entry.refCount--;
      entry.maybeEvict();
    });
  }

  /// Removes [key] from future lookups, evicting once unleased.
  void remove(K key) {
    final entry = _entries.remove(key);
    if (entry == null) return;
    entry.invalidated = true;
    entry.maybeEvict();
  }

  /// Clears all keys from future lookups while keeping leased entries alive
  /// until their readers release.
  void clear() {
    final removed = List<_LeaseEntry<V>>.from(_entries.values);
    _entries.clear();
    for (final entry in removed) {
      entry.invalidated = true;
      entry.maybeEvict();
    }
  }
}

/// Validates that a captured audio stream matches its expected musical
/// duration before promoting it to cache (P2.4).
abstract final class DurationValidator {
  /// Returns `true` when [expected] is unknown (`<= 0`) or [decoded] reaches
  /// within [tolerance] of [expected].
  static bool isComplete({
    required Duration expected,
    required Duration decoded,
    Duration tolerance = const Duration(seconds: 2),
  }) {
    if (expected <= Duration.zero) return true;
    final minAllowed = expected - tolerance;
    return decoded >= (minAllowed.isNegative ? Duration.zero : minAllowed);
  }
}
