import 'package:core_domain/core_domain.dart';

final class PlaylistCopilotResult {
  const PlaylistCopilotResult({
    required this.suggestions,
    required this.flaggedWeakTracks,
  });

  final List<({Track track, double matchScore})> suggestions;
  final List<Track> flaggedWeakTracks;
}

final class AlbumRecommendation {
  const AlbumRecommendation({
    required this.albumTitle,
    required this.artist,
    required this.tracks,
    required this.score,
  });

  final String albumTitle;
  final String artist;
  final List<Track> tracks;
  final double score;
}

/// Stage 3: Maximal Marginal Relevance (MMR) diversity reranker and
/// Playlist AI Co-Pilot.
final class PlaylistCurator {
  const PlaylistCurator({this.lambda = 0.76, this.minArtistSpacing = 3});

  final double lambda;
  final int minArtistSpacing;

  List<Track> rerankMmr({
    required List<Track> candidates,
    required Map<String, double> affinityScores,
    required Map<String, List<double>> embeddings,
    int limit = 20,
  }) {
    if (candidates.isEmpty || limit <= 0) return const [];
    final pool = List<Track>.of(candidates);
    final selected = <Track>[];
    final recentArtists = <String>[];

    while (pool.isNotEmpty && selected.length < limit) {
      var bestIdx = -1;
      var bestMmr = double.negativeInfinity;

      for (var i = 0; i < pool.length; i++) {
        final cand = pool[i];
        final artistKey = cand.artist.trim().toLowerCase();
        final violatesSpacing =
            recentArtists.contains(artistKey) &&
            pool.any(
              (other) =>
                  !recentArtists.contains(other.artist.trim().toLowerCase()),
            );
        if (violatesSpacing) continue;

        final relevance = affinityScores[cand.id] ?? 0.5;
        var maxSim = 0.0;
        final candVec = embeddings[cand.id];
        if (candVec != null && selected.isNotEmpty) {
          for (final prev in selected) {
            final prevVec = embeddings[prev.id];
            if (prevVec == null) continue;
            final sim = EmbeddingRepository.cosineSimilarity(candVec, prevVec);
            if (sim > maxSim) maxSim = sim;
          }
        }
        final mmr = lambda * relevance - (1.0 - lambda) * maxSim;
        if (mmr > bestMmr) {
          bestMmr = mmr;
          bestIdx = i;
        }
      }

      if (bestIdx < 0) bestIdx = 0;
      final picked = pool.removeAt(bestIdx);
      selected.add(picked);
      recentArtists.add(picked.artist.trim().toLowerCase());
      if (recentArtists.length > minArtistSpacing) {
        recentArtists.removeAt(0);
      }
    }
    return selected;
  }

  PlaylistCopilotResult suggestBetterSongsForPlaylist({
    required List<Track> playlistTracks,
    required List<Track> libraryCandidates,
    required Map<String, List<double>> embeddings,
    required Map<String, double> affinityScores,
    Map<String, double> skipRates = const {},
    int limit = 8,
  }) {
    final inPlaylist = {for (final t in playlistTracks) t.id};
    final flagged = playlistTracks
        .where((t) => (skipRates[t.id] ?? 0.0) > 0.5)
        .toList(growable: false);

    // Compute playlist centroid excluding high-skip tracks where possible.
    final centroid = List<double>.filled(16, 0.0);
    var weightSum = 0.0;
    for (final t in playlistTracks) {
      final vec = embeddings[t.id];
      if (vec == null || vec.length < 16) continue;
      final skip = skipRates[t.id] ?? 0.0;
      final w = skip > 0.5 ? 0.25 : 1.0;
      for (var i = 0; i < 16; i++) {
        centroid[i] += vec[i] * w;
      }
      weightSum += w;
    }
    if (weightSum > 0) {
      for (var i = 0; i < 16; i++) {
        centroid[i] /= weightSum;
      }
    }

    final scored = <({Track track, double matchScore})>[];
    for (final cand in libraryCandidates) {
      if (inPlaylist.contains(cand.id)) continue;
      final vec = embeddings[cand.id];
      final sim = (vec != null && weightSum > 0)
          ? EmbeddingRepository.cosineSimilarity(centroid, vec).clamp(0.0, 1.0)
          : 0.5;
      final aff = (affinityScores[cand.id] ?? 0.5).clamp(0.0, 1.0);
      scored.add((track: cand, matchScore: 0.6 * sim + 0.4 * aff));
    }
    scored.sort((a, b) => b.matchScore.compareTo(a.matchScore));

    return PlaylistCopilotResult(
      suggestions: scored.take(limit).toList(growable: false),
      flaggedWeakTracks: flagged,
    );
  }

  /// Ranks library tracks most similar to [seed] by combining cosine
  /// similarity of 16D acoustic/neural embeddings with personalized affinity.
  List<({Track track, double similarity})> similarTracks({
    required Track seed,
    required List<Track> libraryCandidates,
    required Map<String, List<double>> embeddings,
    required Map<String, double> affinityScores,
    int limit = 12,
  }) {
    final seedVec = embeddings[seed.id];
    final scored = <({Track track, double similarity})>[];
    for (final cand in libraryCandidates) {
      if (cand.id == seed.id) continue;
      final vec = embeddings[cand.id];
      final cosine = (seedVec != null && vec != null)
          ? EmbeddingRepository.cosineSimilarity(seedVec, vec).clamp(0.0, 1.0)
          : (cand.genre != null &&
                    seed.genre != null &&
                    cand.genre!.toLowerCase() == seed.genre!.toLowerCase()
                ? 0.72
                : 0.45);
      final aff = (affinityScores[cand.id] ?? 0.5).clamp(0.0, 1.0);
      scored.add((track: cand, similarity: 0.7 * cosine + 0.3 * aff));
    }
    scored.sort((a, b) => b.similarity.compareTo(a.similarity));
    return scored.take(limit).toList(growable: false);
  }

  /// Ranks albums with >= 2 tracks using mean track affinity, unplayed-gem
  /// bonus, and an artist-diversity cap (max 2 albums per artist).
  List<AlbumRecommendation> recommendAlbums({
    required List<Track> library,
    required Map<String, double> trackAffinityScores,
    Set<String> playedTrackIds = const {},
    int limit = 10,
  }) {
    if (library.isEmpty || limit <= 0) return const [];
    final grouped = <String, List<Track>>{};
    for (final track in library) {
      final album = track.album?.trim();
      if (album == null || album.isEmpty) continue;
      final key =
          '${album.toLowerCase()}\u0000${track.artist.trim().toLowerCase()}';
      grouped.putIfAbsent(key, () => <Track>[]).add(track);
    }

    final candidates = <AlbumRecommendation>[];
    for (final tracks in grouped.values) {
      if (tracks.length < 2) continue;
      var totalScore = 0.0;
      var unplayedCount = 0;
      for (final t in tracks) {
        totalScore += trackAffinityScores[t.id] ?? 0.5;
        if (!playedTrackIds.contains(t.id)) {
          unplayedCount++;
        }
      }
      final meanScore = totalScore / tracks.length;
      final unplayedBonus = (unplayedCount / tracks.length) * 0.12;
      candidates.add(
        AlbumRecommendation(
          albumTitle: tracks.first.album!.trim(),
          artist: tracks.first.artist,
          tracks: tracks,
          score: meanScore + unplayedBonus,
        ),
      );
    }
    candidates.sort((a, b) => b.score.compareTo(a.score));

    final selected = <AlbumRecommendation>[];
    final artistCounts = <String, int>{};
    for (final rec in candidates) {
      final artistKey = rec.artist.trim().toLowerCase();
      final count = artistCounts[artistKey] ?? 0;
      if (count >= 2) continue;
      artistCounts[artistKey] = count + 1;
      selected.add(rec);
      if (selected.length >= limit) break;
    }
    return selected;
  }
}
