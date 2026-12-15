import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test(
    'E1: LayoutConfig.defaults returns the 4 default Home sections in order',
    () {
      final config = LayoutConfig.defaults();
      final visibleIds = config.visibleHomeSections.map((s) => s.id).toList();
      expect(visibleIds, [
        'jump_back_in',
        'quick_picks',
        'on_rotation',
        'sonic_mixes',
      ]);
    },
  );

  test('E1: LayoutConfig.fromJson preserves saved section visibility without overwriting', () {
    final saved = LayoutConfig.defaults();
    final customized = saved.copyWith(
      homeSections: {
        ...saved.homeSections,
        'ai_picks': saved.homeSections['ai_picks']!.copyWith(visible: true),
        'jump_back_in': saved.homeSections['jump_back_in']!.copyWith(
          visible: false,
        ),
      },
    );
    final restored = LayoutConfig.fromJson(customized.toJson());
    expect(restored.homeSections['ai_picks']?.visible, isTrue);
    expect(restored.homeSections['jump_back_in']?.visible, isFalse);
  });

  test('E2: HomeShelfReasons.forYou counts only plays within the last 7 days and falls back when empty', () {
    final now = DateTime.utc(2026, 12, 15, 12);
    const tracks = [
      Track(
        id: 'a1',
        title: 'Song A',
        artist: 'Artist A',
        duration: Duration(minutes: 3),
      ),
      Track(
        id: 'b1',
        title: 'Song B',
        artist: 'Artist B',
        duration: Duration(minutes: 3),
      ),
    ];

    // Empty history -> generic fallback
    expect(
      HomeShelfReasons.forYou(
        history: const [],
        libraryTracks: tracks,
        now: now,
      ),
      HomeShelfReasons.forYouFallback,
    );

    // Plays older than 7 days are ignored; 3 plays of Artist A within 7 days win
    final history = [
      for (var i = 0; i < 5; i++)
        PlayHistoryEntry(
          trackId: 'b1',
          playedAt: now.subtract(const Duration(days: 8)),
        ),
      PlayHistoryEntry(
        trackId: 'a1',
        playedAt: now.subtract(const Duration(days: 1)),
      ),
      PlayHistoryEntry(
        trackId: 'a1',
        playedAt: now.subtract(const Duration(days: 2)),
      ),
      PlayHistoryEntry(
        trackId: 'a1',
        playedAt: now.subtract(const Duration(days: 6)),
      ),
      PlayHistoryEntry(
        trackId: 'b1',
        playedAt: now.subtract(const Duration(days: 3)),
      ),
    ];
    expect(
      HomeShelfReasons.forYou(
        history: history,
        libraryTracks: tracks,
        now: now,
      ),
      'Because you played Artist A 3 times this week',
    );
  });

  test(
    'E4: RadioRecommender excludes disliked track IDs from recommend()',
    () async {
      final recommender = RadioRecommender();
      final tracks = [
        const Track(
          id: 't1',
          title: 'Seed',
          artist: 'Artist 1',
          duration: Duration(minutes: 3),
        ),
        const Track(
          id: 't2',
          title: 'Disliked',
          artist: 'Artist 2',
          duration: Duration(minutes: 3),
        ),
        const Track(
          id: 't3',
          title: 'Allowed',
          artist: 'Artist 3',
          duration: Duration(minutes: 3),
        ),
      ];
      final picks = await recommender.recommend(
        seed: tracks[0],
        candidates: tracks,
        queuedTrackIds: const {},
        recentHistory: const [],
        excludedTrackIds: const {'t2'},
      );
      expect(picks.map((t) => t.id), isNot(contains('t2')));
      expect(picks.map((t) => t.id), contains('t3'));
    },
  );
}
