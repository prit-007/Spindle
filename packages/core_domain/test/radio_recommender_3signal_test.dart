import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test('RadioRecommender 3-signal ranker rewards transitions, embeddings, and penalizes early-skipped artists', () async {
    final recommender = RadioRecommender(
      now: () => DateTime.utc(2026, 12, 29, 12),
    );
    const seed = Track(
      id: 'seed',
      title: 'Midnight Drive',
      artist: 'Artist A',
      genre: 'Synthwave',
      duration: Duration(minutes: 4),
    );
    const candTransition = Track(
      id: 'cand_trans',
      title: 'Neon Horizon',
      artist: 'Artist B',
      genre: 'Electronic',
      duration: Duration(minutes: 4),
    );
    const candSkippedArtist = Track(
      id: 'cand_skip_artist',
      title: 'Other Song',
      artist: 'Skipped Artist',
      genre: 'Synthwave',
      duration: Duration(minutes: 4),
    );
    const candEarlySkipped = Track(
      id: 'cand_early_skip',
      title: 'Skipped Track',
      artist: 'Artist A',
      genre: 'Synthwave',
      duration: Duration(minutes: 4),
    );
    const candNeutral = Track(
      id: 'cand_neutral',
      title: 'Plain Song',
      artist: 'Artist C',
      genre: 'Synthwave',
      duration: Duration(minutes: 4),
    );

    final ranked = await recommender.recommend(
      seed: seed,
      candidates: const [
        candEarlySkipped,
        candSkippedArtist,
        candNeutral,
        candTransition,
      ],
      queuedTrackIds: const {},
      recentHistory: const [],
      transitionCounts: const {'cand_trans': 4},
      earlySkippedTrackIds: const {'cand_early_skip'},
      penalizedArtists: const {'skipped artist'},
    );

    // Early-skipped track is excluded completely.
    expect(ranked.map((t) => t.id), isNot(contains('cand_early_skip')));
    // Transition-linked track ranks #1, and penalized artist ranks last.
    expect(ranked.first.id, 'cand_trans');
    expect(ranked.last.id, 'cand_skip_artist');
  });
}
