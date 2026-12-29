import 'dart:convert';

import 'package:drift/drift.dart';

import 'database.dart';

/// Persists [InteractionEvents] and [AiModelState] in Drift SQLite.
final class DriftAiStateRepository {
  DriftAiStateRepository(this._db);

  final AppDatabase _db;

  Future<void> recordEvent({
    required String trackId,
    required String eventType,
    required double reward,
    required int hourOfDay,
    required int dayOfWeek,
    String? moodContext,
    DateTime? at,
  }) async {
    await _db
        .into(_db.interactionEvents)
        .insert(
          InteractionEventsCompanion.insert(
            trackId: trackId,
            eventType: eventType,
            reward: reward,
            hourOfDay: hourOfDay,
            dayOfWeek: dayOfWeek,
            moodContext: Value(moodContext),
            createdAtMs: (at ?? DateTime.now().toUtc()).millisecondsSinceEpoch,
          ),
        );
  }

  Future<List<InteractionEventRow>> recentEvents({int limit = 200}) {
    return (_db.select(_db.interactionEvents)
          ..orderBy([(e) => OrderingTerm.desc(e.createdAtMs)])
          ..limit(limit))
        .get();
  }

  Future<void> saveModelState(
    Map<String, dynamic> stateJson, {
    required int trainedEventCount,
  }) async {
    await _db
        .into(_db.aiModelState)
        .insertOnConflictUpdate(
          AiModelStateCompanion.insert(
            singletonId: const Value(1),
            stateJson: jsonEncode(stateJson),
            trainedEventCount: Value(trainedEventCount),
            updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
  }

  Future<Map<String, dynamic>?> loadModelState() async {
    final row = await (_db.select(
      _db.aiModelState,
    )..where((t) => t.singletonId.equals(1))).getSingleOrNull();
    if (row == null) return null;
    final decoded = jsonDecode(row.stateJson);
    return decoded is Map<String, dynamic> ? decoded : null;
  }

  /// Records a completed `(fromTrackId -> toTrackId)` session transition for
  /// the 3-signal Queue-Next ranker.
  Future<void> recordTransition({
    required String fromTrackId,
    required String toTrackId,
    DateTime? at,
  }) async {
    final now = (at ?? DateTime.now()).toLocal();
    await recordEvent(
      trackId: toTrackId,
      eventType: 'transition',
      reward: 1.0,
      hourOfDay: now.hour,
      dayOfWeek: now.weekday,
      moodContext: fromTrackId,
      at: now.toUtc(),
    );
  }

  /// Loads aggregated `(fromTrackId -> {toTrackId: count})` transitions from
  /// recent `interaction_events` rows.
  Future<Map<String, Map<String, int>>> loadTransitionCounts({
    int limit = 1000,
  }) async {
    final rows =
        await (_db.select(_db.interactionEvents)
              ..where((e) => e.eventType.equals('transition'))
              ..orderBy([(e) => OrderingTerm.desc(e.createdAtMs)])
              ..limit(limit))
            .get();
    final counts = <String, Map<String, int>>{};
    for (final row in rows) {
      final fromId = row.moodContext;
      if (fromId == null || fromId.isEmpty) continue;
      final bucket = counts.putIfAbsent(fromId, () => <String, int>{});
      bucket[row.trackId] = (bucket[row.trackId] ?? 0) + 1;
    }
    return counts;
  }

  /// Loads track IDs that were early-skipped (`< 20s`) within [window].
  Future<Set<String>> loadRecentEarlySkippedIds({
    Duration window = const Duration(days: 7),
  }) async {
    final cutoffMs = DateTime.now()
        .toUtc()
        .subtract(window)
        .millisecondsSinceEpoch;
    final rows =
        await (_db.select(_db.interactionEvents)..where(
              (e) =>
                  e.eventType.equals('early_skip') &
                  e.createdAtMs.isBiggerOrEqualValue(cutoffMs),
            ))
            .get();
    return {for (final r in rows) r.trackId};
  }
}
