import '../contracts/play_history_repository.dart';
import '../models/track.dart';

/// Time-of-day bucket for personalized offline dashboard shelves.
enum DashboardDayPart {
  morning,
  afternoon,
  evening,
  lateNight;

  static DashboardDayPart fromHour(int hour) {
    if (hour >= 5 && hour < 12) return DashboardDayPart.morning;
    if (hour >= 12 && hour < 17) return DashboardDayPart.afternoon;
    if (hour >= 17 && hour < 22) return DashboardDayPart.evening;
    return DashboardDayPart.lateNight;
  }
}

/// Computed offline Home shelves derived from local library + play history.
final class OfflineDashboardShelves {
  const OfflineDashboardShelves({
    required this.quickPicks,
    required this.timeOfDayPicks,
    required this.forgottenFavorites,
    required this.dayPart,
  });

  final List<Track> quickPicks;
  final List<Track> timeOfDayPicks;
  final List<Track> forgottenFavorites;
  final DashboardDayPart dayPart;
}

/// Pure-Dart deterministic scorer for the online-like offline dashboard:
/// - Quick Picks (`plays_14d * 2.0 + completions * 1.5 - early_skips * 2.0`
///   with recency decay)
/// - Time-of-Day Rhythm (`morning`, `afternoon`, `evening`, `lateNight`)
/// - Forgotten Favorites (`>= 2` plays, high completion, not played in >30d)
final class OfflineDashboardRanker {
  const OfflineDashboardRanker();

  OfflineDashboardShelves compute({
    required List<Track> library,
    required List<PlayHistoryEntry> history,
    Set<String> earlySkippedIds = const {},
    DateTime? now,
    int limitPerShelf = 12,
  }) {
    if (library.isEmpty) {
      final current = (now ?? DateTime.now()).toLocal();
      return OfflineDashboardShelves(
        quickPicks: const [],
        timeOfDayPicks: const [],
        forgottenFavorites: const [],
        dayPart: DashboardDayPart.fromHour(current.hour),
      );
    }

    final current = (now ?? DateTime.now()).toUtc();
    final dayPart = DashboardDayPart.fromHour(current.hour);
    final cutoff14d = current.subtract(const Duration(days: 14));
    final cutoff30d = current.subtract(const Duration(days: 30));

    final byId = <String, Track>{for (final t in library) t.id: t};
    final plays14d = <String, int>{};
    final totalPlays = <String, int>{};
    final completions = <String, int>{};
    final sameDayPartPlays = <String, int>{};
    final lastPlayedAt = <String, DateTime>{};

    for (final entry in history) {
      final track = byId[entry.trackId];
      if (track == null) continue;
      final playedAt = entry.playedAt.toUtc();

      totalPlays[track.id] = (totalPlays[track.id] ?? 0) + 1;
      if (playedAt.isAfter(cutoff14d)) {
        plays14d[track.id] = (plays14d[track.id] ?? 0) + 1;
      }
      final trackMs = track.duration.inMilliseconds;
      if (trackMs <= 0 ||
          entry.durationPlayed.inMilliseconds >= (trackMs * 0.75)) {
        completions[track.id] = (completions[track.id] ?? 0) + 1;
      }
      if (DashboardDayPart.fromHour(playedAt.hour) == dayPart) {
        sameDayPartPlays[track.id] = (sameDayPartPlays[track.id] ?? 0) + 1;
      }
      final prevLast = lastPlayedAt[track.id];
      if (prevLast == null || playedAt.isAfter(prevLast)) {
        lastPlayedAt[track.id] = playedAt;
      }
    }

    // 1. Quick Picks
    final quickScored = <({Track track, double score})>[];
    for (final track in library) {
      final p14 = plays14d[track.id] ?? 0;
      final comp = completions[track.id] ?? 0;
      final skipPenalty = earlySkippedIds.contains(track.id) ? 2.0 : 0.0;
      final daysAgo = lastPlayedAt[track.id] != null
          ? current.difference(lastPlayedAt[track.id]!).inDays.clamp(0, 90)
          : 30;
      final decay = 1.0 / (1.0 + daysAgo * 0.05);
      final score = (p14 * 2.0 + comp * 1.5) * decay - skipPenalty;
      if (score > 0) {
        quickScored.add((track: track, score: score));
      }
    }
    quickScored.sort((a, b) => b.score.compareTo(a.score));

    // 2. Time-of-Day Picks
    final todScored = <({Track track, int count})>[];
    for (final entry in sameDayPartPlays.entries) {
      if (earlySkippedIds.contains(entry.key)) continue;
      final t = byId[entry.key];
      if (t != null) {
        todScored.add((track: t, count: entry.value));
      }
    }
    todScored.sort((a, b) => b.count.compareTo(a.count));

    // 3. Forgotten Favorites
    final forgottenScored = <({Track track, double score})>[];
    for (final track in library) {
      if (earlySkippedIds.contains(track.id)) continue;
      final plays = totalPlays[track.id] ?? 0;
      final comp = completions[track.id] ?? 0;
      final last = lastPlayedAt[track.id];
      if (plays >= 2 &&
          last != null &&
          last.isBefore(cutoff30d) &&
          (comp / plays) >= 0.8) {
        forgottenScored.add((track: track, score: plays + comp * 0.5));
      }
    }
    forgottenScored.sort((a, b) => b.score.compareTo(a.score));

    return OfflineDashboardShelves(
      quickPicks: quickScored
          .take(limitPerShelf)
          .map((e) => e.track)
          .toList(growable: false),
      timeOfDayPicks: todScored
          .take(limitPerShelf)
          .map((e) => e.track)
          .toList(growable: false),
      forgottenFavorites: forgottenScored
          .take(limitPerShelf)
          .map((e) => e.track)
          .toList(growable: false),
      dayPart: dayPart,
    );
  }
}
