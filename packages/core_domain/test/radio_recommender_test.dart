import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

Track _t(
  String id, {
  String artist = 'Artist A',
  String? genre = 'Electronic',
  int? year = 2024,
}) => Track(
  id: id,
  title: 'Track $id',
  artist: artist,
  genre: genre,
  year: year,
  uri: Uri.file('/music/$id.flac'),
);

void main() {
  test(
    'RadioRecommender builds radio excluding seed, queued, and cooldown tracks',
    () async {
      final seed = _t('seed', artist: 'Aurora', genre: 'Synthwave', year: 2024);
      final candidateMatch = _t(
        'c1',
        artist: 'Aurora',
        genre: 'Synthwave',
        year: 2024,
      );
      final candidateGenre = _t(
        'c2',
        artist: 'Mira',
        genre: 'Synthwave',
        year: 2023,
      );
      final candidateOther = _t(
        'c3',
        artist: 'RockBand',
        genre: 'Rock',
        year: 1995,
      );
      final inCooldown = _t(
        'cool',
        artist: 'Aurora',
        genre: 'Synthwave',
        year: 2024,
      );
      final alreadyQueued = _t(
        'queued',
        artist: 'Aurora',
        genre: 'Synthwave',
        year: 2024,
      );

      final recommender = RadioRecommender(
        cooldown: const Duration(hours: 2),
        now: () => DateTime.utc(2026, 12, 8, 12),
      );

      final picks = await recommender.recommend(
        seed: seed,
        candidates: [
          seed,
          candidateOther,
          candidateGenre,
          candidateMatch,
          inCooldown,
          alreadyQueued,
        ],
        queuedTrackIds: {'queued'},
        recentHistory: [
          PlayHistoryEntry(
            trackId: 'cool',
            sourceId: 'local',
            playedAt: DateTime.utc(2026, 12, 8, 11, 30),
          ),
        ],
        limit: 5,
      );

      expect(picks.map((t) => t.id), ['c1', 'c2', 'c3']);
    },
  );

  test(
    'RadioRecommender boosts tracks with higher play history counts',
    () async {
      final seed = _t('seed', artist: 'A', genre: 'Pop', year: 2024);
      final unplayed = _t('u1', artist: 'B', genre: 'Jazz', year: 2010);
      final favorite = _t('fav', artist: 'C', genre: 'Jazz', year: 2010);

      final recommender = RadioRecommender(
        cooldown: const Duration(hours: 1),
        now: () => DateTime.utc(2026, 12, 8, 12),
      );

      final picks = await recommender.recommend(
        seed: seed,
        candidates: [unplayed, favorite],
        queuedTrackIds: const {},
        recentHistory: [
          for (var i = 0; i < 4; i++)
            PlayHistoryEntry(
              trackId: 'fav',
              sourceId: 'local',
              playedAt: DateTime.utc(2026, 12, 1, i),
            ),
        ],
        limit: 2,
      );

      expect(picks.first.id, 'fav');
    },
  );

  test(
    'RadioRecommender boosts acoustically similar tracks via embeddings',
    () async {
      final seed = _t('seed', artist: 'A', genre: null, year: null);
      final dissimilar = _t('d1', artist: 'B', genre: null, year: null);
      final similar = _t('s1', artist: 'C', genre: null, year: null);

      final recommender = RadioRecommender(
        now: () => DateTime.utc(2026, 12, 8, 12),
      );

      final picks = await recommender.recommend(
        seed: seed,
        candidates: [dissimilar, similar],
        queuedTrackIds: const {},
        recentHistory: const [],
        embeddings: const {
          'seed': [1.0, 0.0, 0.0],
          'd1': [0.0, 1.0, 0.0],
          's1': [0.98, 0.19, 0.0],
        },
        limit: 2,
      );

      expect(picks.first.id, 's1');
      expect(
        EmbeddingRepository.cosineSimilarity([1.0, 0.0], [1.0, 0.0]),
        closeTo(1.0, 1e-6),
      );
    },
  );
}
