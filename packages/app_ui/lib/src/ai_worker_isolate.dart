import 'dart:async';
import 'dart:isolate';

import 'package:core_domain/core_domain.dart';
import 'package:local_ai/local_ai.dart';

/// Long-lived background worker isolate for heavy local-library AI & ranking
/// tasks (`OfflineDashboardRanker`, `PlaylistCurator.recommendAlbums`, and
/// `LocalAiTrainer.warmStartFromHistory`) so 5k–20k+ track libraries never
/// drop frames on the UI isolate.
final class AiWorkerIsolate {
  Isolate? _isolate;
  SendPort? _workerPort;
  ReceivePort? _receivePort;
  Future<SendPort>? _starting;
  int _nextId = 1;
  final Map<int, Completer<Object?>> _pending = {};
  bool _disposed = false;

  Future<SendPort> _ensureStarted() async {
    if (_disposed) {
      throw StateError('AiWorkerIsolate has been disposed.');
    }
    final existing = _workerPort;
    if (existing != null) return existing;
    final inFlight = _starting;
    if (inFlight != null) return inFlight;

    final startCompleter = Completer<SendPort>();
    _starting = startCompleter.future;

    final rp = ReceivePort();
    _receivePort = rp;
    final readyCompleter = Completer<SendPort>();
    rp.listen((message) {
      if (message is SendPort) {
        _workerPort = message;
        if (!readyCompleter.isCompleted) {
          readyCompleter.complete(message);
        }
        return;
      }
      if (message is List && message.length >= 2) {
        final id = message[0] as int;
        final completer = _pending.remove(id);
        if (completer == null) return;
        if (message.length == 3 && message[2] != null) {
          completer.completeError(StateError(message[2].toString()));
        } else {
          completer.complete(message[1]);
        }
      }
    });

    try {
      _isolate = await Isolate.spawn(_workerMain, rp.sendPort);
      final port = await readyCompleter.future;
      startCompleter.complete(port);
      return port;
    } catch (error, stack) {
      startCompleter.completeError(error, stack);
      rethrow;
    }
  }

  Future<T> _call<T>(String op, Map<String, Object?> args) async {
    final port = await _ensureStarted();
    final id = _nextId++;
    final completer = Completer<Object?>();
    _pending[id] = completer;
    port.send(<Object?>[id, op, args]);
    final result = await completer.future;
    return result as T;
  }

  /// Runs [LocalAiTrainer.warmStartFromHistory] on the worker isolate and
  /// returns the updated `toJson()` map.
  Future<Map<String, dynamic>> warmStart({
    required Map<String, dynamic> trainerJson,
    required List<
      ({
        List<double> embedding,
        int hourOfDay,
        int dayOfWeek,
        bool completed,
        bool isLiked,
        bool inPlaylist,
      })
    >
    samples,
  }) async {
    final rawSamples = [
      for (final s in samples)
        <Object?>[
          s.embedding,
          s.hourOfDay,
          s.dayOfWeek,
          s.completed,
          s.isLiked,
          s.inPlaylist,
        ],
    ];
    final result = await _call<Map<Object?, Object?>>('warmStart', {
      'trainerJson': trainerJson,
      'samples': rawSamples,
    });
    return Map<String, dynamic>.from(result);
  }

  /// Runs [PlaylistCurator.recommendAlbums] on the worker isolate.
  Future<List<AlbumRecommendation>> recommendAlbums({
    required Map<String, dynamic> trainerJson,
    required List<Track> library,
    required Set<String> playedTrackIds,
    required int hourOfDay,
    required int dayOfWeek,
    required MoodFilter mood,
    int limit = 10,
  }) async {
    final trackIndex = <String, Track>{for (final t in library) t.id: t};
    final rawTracks = [
      for (final t in library)
        <Object?>[t.id, t.title, t.artist, t.album, t.genre],
    ];
    final rawResult = await _call<List<Object?>>('recommendAlbums', {
      'trainerJson': trainerJson,
      'tracks': rawTracks,
      'playedIds': playedTrackIds.toList(growable: false),
      'hourOfDay': hourOfDay,
      'dayOfWeek': dayOfWeek,
      'moodIndex': mood.index,
      'limit': limit,
    });
    final recs = <AlbumRecommendation>[];
    for (final entry in rawResult) {
      if (entry is! List || entry.length < 4) continue;
      final trackIds = (entry[2] as List).cast<String>();
      final resolved = <Track>[for (final id in trackIds) ?trackIndex[id]];
      if (resolved.length < 2) continue;
      recs.add(
        AlbumRecommendation(
          albumTitle: entry[0] as String,
          artist: entry[1] as String,
          tracks: resolved,
          score: (entry[3] as num).toDouble(),
        ),
      );
    }
    return recs;
  }

  /// Runs [OfflineDashboardRanker.compute] on the worker isolate.
  Future<OfflineDashboardShelves> computeHomeShelves({
    required List<Track> library,
    required List<PlayHistoryEntry> history,
    required Set<String> earlySkippedIds,
    int limitPerShelf = 12,
  }) async {
    final trackIndex = <String, Track>{for (final t in library) t.id: t};
    final rawTracks = [
      for (final t in library)
        <Object?>[
          t.id,
          t.title,
          t.artist,
          t.album,
          t.genre,
          t.duration.inMilliseconds,
        ],
    ];
    final rawHistory = [
      for (final h in history)
        <Object?>[
          h.trackId,
          h.playedAt.millisecondsSinceEpoch,
          h.durationPlayed.inMilliseconds,
        ],
    ];
    final rawResult = await _call<Map<Object?, Object?>>('computeHomeShelves', {
      'tracks': rawTracks,
      'history': rawHistory,
      'earlySkippedIds': earlySkippedIds.toList(growable: false),
      'limitPerShelf': limitPerShelf,
    });
    List<Track> decodeIds(Object? raw) => [
      for (final id in (raw as List? ?? const []).cast<String>())
        ?trackIndex[id],
    ];
    return OfflineDashboardShelves(
      quickPicks: decodeIds(rawResult['quickPicks']),
      timeOfDayPicks: decodeIds(rawResult['timeOfDayPicks']),
      forgottenFavorites: decodeIds(rawResult['forgottenFavorites']),
      dayPart: DashboardDayPart.values[(rawResult['dayPart'] as int?) ?? 0],
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final c in _pending.values) {
      if (!c.isCompleted) {
        c.completeError(StateError('AiWorkerIsolate disposed'));
      }
    }
    _pending.clear();
    _receivePort?.close();
    _receivePort = null;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _workerPort = null;
  }
}

void _workerMain(SendPort mainPort) {
  final rp = ReceivePort();
  mainPort.send(rp.sendPort);

  rp.listen((message) {
    if (message is! List || message.length < 3) return;
    final id = message[0] as int;
    final op = message[1] as String;
    final args = (message[2] as Map).cast<String, Object?>();
    try {
      switch (op) {
        case 'warmStart':
          final trainer = LocalAiTrainer.fromJson(
            Map<String, dynamic>.from(args['trainerJson']! as Map),
          );
          final rawSamples = (args['samples']! as List).cast<List<Object?>>();
          trainer.warmStartFromHistory([
            for (final s in rawSamples)
              (
                embedding: (s[0]! as List).cast<double>(),
                hourOfDay: s[1]! as int,
                dayOfWeek: s[2]! as int,
                completed: s[3]! as bool,
                isLiked: s[4]! as bool,
                inPlaylist: s[5]! as bool,
              ),
          ]);
          mainPort.send(<Object?>[id, trainer.toJson()]);
        case 'recommendAlbums':
          final trainer = LocalAiTrainer.fromJson(
            Map<String, dynamic>.from(args['trainerJson']! as Map),
          );
          final rawTracks = (args['tracks']! as List).cast<List<Object?>>();
          final playedIds = (args['playedIds']! as List).cast<String>().toSet();
          final ctx = AiContext.fromHour(
            args['hourOfDay']! as int,
            dayOfWeek: args['dayOfWeek']! as int,
            mood:
                MoodFilter.values[(args['moodIndex']! as int).clamp(
                  0,
                  MoodFilter.values.length - 1,
                )],
          );
          final tracks = <Track>[
            for (final t in rawTracks)
              Track(
                id: t[0]! as String,
                title: t[1]! as String,
                artist: t[2]! as String,
                album: t[3] as String?,
                genre: t[4] as String?,
              ),
          ];
          final scores = <String, double>{
            for (final t in tracks)
              t.id: trainer.scoreTrack(
                trackId: t.id,
                embedding: _workerFallbackEmb(t.id),
                ctx: ctx,
                artist: t.artist,
                album: t.album,
                genre: t.genre,
              ),
          };
          const curator = PlaylistCurator();
          final recs = curator.recommendAlbums(
            library: tracks,
            trackAffinityScores: scores,
            playedTrackIds: playedIds,
            limit: (args['limit'] as int?) ?? 10,
          );
          mainPort.send(<Object?>[
            id,
            [
              for (final r in recs)
                <Object?>[
                  r.albumTitle,
                  r.artist,
                  [for (final t in r.tracks) t.id],
                  r.score,
                ],
            ],
          ]);
        case 'computeHomeShelves':
          final rawTracks = (args['tracks']! as List).cast<List<Object?>>();
          final rawHistory = (args['history']! as List).cast<List<Object?>>();
          final earlySkipped = (args['earlySkippedIds']! as List)
              .cast<String>()
              .toSet();
          final tracks = <Track>[
            for (final t in rawTracks)
              Track(
                id: t[0]! as String,
                title: t[1]! as String,
                artist: t[2]! as String,
                album: t[3] as String?,
                genre: t[4] as String?,
                duration: Duration(milliseconds: t[5]! as int),
              ),
          ];
          final history = <PlayHistoryEntry>[
            for (final h in rawHistory)
              PlayHistoryEntry(
                trackId: h[0]! as String,
                playedAt: DateTime.fromMillisecondsSinceEpoch(h[1]! as int),
                durationPlayed: Duration(milliseconds: h[2]! as int),
              ),
          ];
          final shelves = const OfflineDashboardRanker().compute(
            library: tracks,
            history: history,
            earlySkippedIds: earlySkipped,
            limitPerShelf: (args['limitPerShelf'] as int?) ?? 12,
          );
          mainPort.send(<Object?>[
            id,
            <String, Object?>{
              'quickPicks': [for (final t in shelves.quickPicks) t.id],
              'timeOfDayPicks': [for (final t in shelves.timeOfDayPicks) t.id],
              'forgottenFavorites': [
                for (final t in shelves.forgottenFavorites) t.id,
              ],
              'dayPart': shelves.dayPart.index,
            },
          ]);
        default:
          mainPort.send(<Object?>[id, null, 'Unknown op: $op']);
      }
    } catch (error) {
      mainPort.send(<Object?>[id, null, error.toString()]);
    }
  });
}

List<double> _workerFallbackEmb(String trackId) {
  var seed = trackId.hashCode;
  return List<double>.generate(16, (_) {
    seed = (seed * 1664525 + 1013904223) & 0x7fffffff;
    return (seed % 1000) / 1000.0;
  });
}
