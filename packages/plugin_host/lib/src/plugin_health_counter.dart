import 'package:core_domain/core_domain.dart';

/// Immutable per-plugin-profile resolution health counters (P0.6).
///
/// Tracks aggregate resolve successes/failures per plugin ID without ever
/// storing track titles, IDs, or user data.
final class PluginHealthStats {
  const PluginHealthStats({
    required this.pluginId,
    this.successes = 0,
    this.failures = 0,
    this.lastFailure,
  });

  final String pluginId;
  final int successes;
  final int failures;
  final FailureCategory? lastFailure;

  PluginHealthStats copyWith({
    int? successes,
    int? failures,
    FailureCategory? lastFailure,
  }) => PluginHealthStats(
    pluginId: pluginId,
    successes: successes ?? this.successes,
    failures: failures ?? this.failures,
    lastFailure: lastFailure ?? this.lastFailure,
  );
}

/// Counts stream resolution successes and failures per plugin profile (P0.6).
final class PluginHealthCounter {
  final Map<String, PluginHealthStats> _stats = <String, PluginHealthStats>{};

  void recordSuccess(String pluginId) {
    final current = _stats[pluginId] ?? PluginHealthStats(pluginId: pluginId);
    _stats[pluginId] = current.copyWith(successes: current.successes + 1);
  }

  void recordFailure(String pluginId, {FailureCategory? category}) {
    final current = _stats[pluginId] ?? PluginHealthStats(pluginId: pluginId);
    _stats[pluginId] = current.copyWith(
      failures: current.failures + 1,
      lastFailure: category,
    );
  }

  PluginHealthStats statsFor(String pluginId) =>
      _stats[pluginId] ?? PluginHealthStats(pluginId: pluginId);

  Map<String, PluginHealthStats> get snapshot =>
      Map<String, PluginHealthStats>.unmodifiable(_stats);

  String formatSummary() {
    if (_stats.isEmpty) return 'none';
    return _stats.values
        .map((s) {
          final tail = s.lastFailure == null ? '' : ' (${s.lastFailure!.name})';
          return '${s.pluginId}: ${s.successes} ok / ${s.failures} fail$tail';
        })
        .join('; ');
  }
}
