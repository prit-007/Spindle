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
}
