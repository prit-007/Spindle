import 'package:core_domain/core_domain.dart';
import 'package:local_ai/local_ai.dart';
import 'package:test/test.dart';

List<double> _vec({
  double tempo = 0.5,
  double rms = 0.5,
  double crest = 0.5,
  double centroid = 0.5,
  double flux = 0.5,
  double subBass = 0.3,
  double vocal = 0.4,
}) => [
  tempo,
  rms,
  crest,
  centroid,
  0.5,
  flux,
  0.3,
  subBass,
  0.4,
  0.3,
  tempo,
  vocal,
  0.0,
  0.0,
  0.0,
  0.0,
];

void main() {
  test('MoodScorer scores acoustic profiles and calibrates from feedback', () {
    final scorer = MoodScorer();
    final energetic = _vec(tempo: 0.9, rms: 0.9, subBass: 0.85, flux: 0.8);
    final calm = _vec(tempo: 0.15, rms: 0.15, centroid: 0.2, flux: 0.1);

    final eScores = scorer.score(energetic);
    final cScores = scorer.score(calm);

    expect(
      eScores[MoodFilter.energy]!,
      greaterThan(cScores[MoodFilter.energy]!),
    );
    expect(
      cScores[MoodFilter.lateNight]!,
      greaterThan(eScores[MoodFilter.lateNight]!),
    );

    final before = scorer.score(calm)[MoodFilter.focus]!;
    scorer.calibrate(calm, MoodFilter.focus, positive: true);
    final after = scorer.score(calm)[MoodFilter.focus]!;
    expect(after, greaterThan(before));
  });

  test('LocalAiTrainer learns from completions vs early skips and serializes state', () {
    final trainer = LocalAiTrainer();
    final rockVec = _vec(tempo: 0.85, rms: 0.9, subBass: 0.8);
    final chillVec = _vec(tempo: 0.2, rms: 0.2, centroid: 0.25);

    for (var i = 0; i < 6; i++) {
      trainer.recordInteraction(
        InteractionEvent(
          trackId: 'chill',
          type: InteractionType.complete,
          hourOfDay: 22,
          dayOfWeek: 5,
          moodContext: MoodFilter.chill,
        ),
        chillVec,
      );
      trainer.recordInteraction(
        InteractionEvent(
          trackId: 'rock',
          type: InteractionType.skipEarly,
          hourOfDay: 22,
          dayOfWeek: 5,
          moodContext: MoodFilter.chill,
        ),
        rockVec,
      );
    }

    final ctx = AiContext.fromHour(22, dayOfWeek: 5, mood: MoodFilter.chill);
    expect(
      trainer.predictAffinity(chillVec, ctx),
      greaterThan(trainer.predictAffinity(rockVec, ctx)),
    );

    final restored = LocalAiTrainer.fromJson(trainer.toJson());
    expect(restored.trainedEventCount, trainer.trainedEventCount);
    expect(
      restored.predictAffinity(chillVec, ctx),
      closeTo(trainer.predictAffinity(chillVec, ctx), 1e-6),
    );
  });

  test('PlaylistCurator enforces MMR artist spacing and suggests playlist improvements', () {
    final curator = PlaylistCurator();
    final candidates = [
      for (var i = 0; i < 4; i++)
        Track(id: 'a$i', title: 'Track A$i', artist: 'Artist A'),
      const Track(id: 'b1', title: 'Track B1', artist: 'Artist B'),
      const Track(id: 'c1', title: 'Track C1', artist: 'Artist C'),
      const Track(id: 'd1', title: 'Track D1', artist: 'Artist D'),
    ];
    final scores = {
      for (var i = 0; i < 4; i++) 'a$i': 0.95 - i * 0.01,
      'b1': 0.85,
      'c1': 0.80,
      'd1': 0.75,
    };
    final embeddings = {for (final t in candidates) t.id: _vec(tempo: 0.5)};

    final curated = curator.rerankMmr(
      candidates: candidates,
      affinityScores: scores,
      embeddings: embeddings,
      limit: 5,
    );

    expect(curated.first.artist, 'Artist A');
    expect(curated[1].artist, isNot('Artist A'));
    expect(curated[2].artist, isNot('Artist A'));

    final similar = curator.similarTracks(
      seed: const Track(
        id: 'seed',
        title: 'Seed',
        artist: 'X',
        genre: 'Ambient',
      ),
      libraryCandidates: [
        const Track(id: 'm1', title: 'M1', artist: 'Y', genre: 'Ambient'),
        const Track(id: 'm2', title: 'M2', artist: 'Z', genre: 'Metal'),
      ],
      embeddings: {
        'seed': _vec(tempo: 0.2, rms: 0.2),
        'm1': _vec(tempo: 0.21, rms: 0.21),
        'm2': _vec(tempo: 0.9, rms: 0.9),
      },
      affinityScores: {'m1': 0.8, 'm2': 0.5},
      limit: 2,
    );
    expect(similar.first.track.id, 'm1');

    final copilot = curator.suggestBetterSongsForPlaylist(
      playlistTracks: [candidates[0], candidates[4]],
      libraryCandidates: candidates,
      embeddings: embeddings,
      affinityScores: scores,
      skipRates: {'a0': 0.75, 'b1': 0.05},
    );
    expect(copilot.flaggedWeakTracks.map((t) => t.id), contains('a0'));
    expect(copilot.suggestions, isNotEmpty);
  });

  test('LocalAiTrainer supports warmStartFromHistory, classifyListenProgress, and 30-day decay', () {
    expect(
      LocalAiTrainer.classifyListenProgress(
        listened: const Duration(seconds: 180),
        total: const Duration(seconds: 200),
        completed: false,
      ),
      InteractionType.complete,
    );
    expect(
      LocalAiTrainer.classifyListenProgress(
        listened: const Duration(seconds: 10),
        total: const Duration(seconds: 200),
        completed: false,
      ),
      InteractionType.skipEarly,
    );
    expect(
      LocalAiTrainer.classifyListenProgress(
        listened: const Duration(seconds: 165),
        total: const Duration(seconds: 200),
        completed: false,
      ),
      InteractionType.partial,
    );

    final trainer = LocalAiTrainer();
    final warmEmb = _vec(tempo: 0.7, rms: 0.8);
    trainer.warmStartFromHistory([
      (
        embedding: warmEmb,
        hourOfDay: 22,
        dayOfWeek: 5,
        completed: true,
        isLiked: true,
        inPlaylist: false,
      ),
    ]);
    expect(trainer.trainedEventCount, greaterThan(0));

    final ctx = AiContext.fromHour(22, dayOfWeek: 5);
    final beforeDecay = trainer.predictAffinity(
      warmEmb,
      ctx,
      includeExploration: false,
    );
    trainer.applyTimeDecay(elapsed: const Duration(days: 30));
    final afterDecay = trainer.predictAffinity(
      warmEmb,
      ctx,
      includeExploration: false,
    );
    expect(afterDecay, lessThan(beforeDecay));

    trainer.explorationAlpha = 0.45;
    final roundTrip = LocalAiTrainer.fromJson(trainer.toJson());
    expect(roundTrip.explorationAlpha, closeTo(0.45, 1e-6));
  });

  test('LocalAiTrainer learns in 1 interaction via entity posteriors and session momentum', () {
    final trainer = LocalAiTrainer();
    final ctx = AiContext.fromHour(21, dayOfWeek: 5);
    final likeEmb = _vec(tempo: 0.25, rms: 0.35);
    final skipEmb = _vec(tempo: 0.90, rms: 0.95);

    trainer.recordTrackFeedback(
      event: const InteractionEvent(
        trackId: 't_like',
        type: InteractionType.like,
        hourOfDay: 21,
        dayOfWeek: 5,
      ),
      embedding: likeEmb,
      artist: 'A.R. Rahman',
      album: 'Roja',
      genre: 'Soundtrack',
    );
    trainer.recordTrackFeedback(
      event: const InteractionEvent(
        trackId: 't_skip',
        type: InteractionType.skipEarly,
        hourOfDay: 21,
        dayOfWeek: 5,
      ),
      embedding: skipEmb,
      artist: 'Noise Band',
      album: 'Loud',
      genre: 'Noise',
    );

    final sameVibeScore = trainer.scoreTrack(
      trackId: 't_next_rahman',
      embedding: _vec(tempo: 0.27, rms: 0.36),
      ctx: ctx,
      artist: 'A.R. Rahman',
      album: 'Bombay',
      genre: 'Soundtrack',
    );
    final skippedVibeScore = trainer.scoreTrack(
      trackId: 't_next_noise',
      embedding: _vec(tempo: 0.88, rms: 0.92),
      ctx: ctx,
      artist: 'Noise Band',
      album: 'Loud',
      genre: 'Noise',
    );

    expect(sameVibeScore, greaterThan(skippedVibeScore + 0.5));

    final roundTrip = LocalAiTrainer.fromJson(trainer.toJson());
    expect(
      roundTrip.scoreTrack(
        trackId: 't_next_rahman',
        embedding: _vec(tempo: 0.27, rms: 0.36),
        ctx: ctx,
        artist: 'A.R. Rahman',
        album: 'Bombay',
        genre: 'Soundtrack',
      ),
      closeTo(sameVibeScore, 1e-6),
    );
  });

  test(
    'PlaylistCurator.recommendAlbums ranks albums with artist diversity',
    () {
      const curator = PlaylistCurator();
      final tracks = [
        const Track(
          id: 'a1',
          title: 'R1',
          artist: 'A.R. Rahman',
          album: 'Roja',
        ),
        const Track(
          id: 'a2',
          title: 'R2',
          artist: 'A.R. Rahman',
          album: 'Roja',
        ),
        const Track(
          id: 'b1',
          title: 'B1',
          artist: 'A.R. Rahman',
          album: 'Bombay',
        ),
        const Track(
          id: 'b2',
          title: 'B2',
          artist: 'A.R. Rahman',
          album: 'Bombay',
        ),
        const Track(
          id: 'c1',
          title: 'C1',
          artist: 'A.R. Rahman',
          album: 'Dil Se',
        ),
        const Track(
          id: 'c2',
          title: 'C2',
          artist: 'A.R. Rahman',
          album: 'Dil Se',
        ),
        const Track(
          id: 'n1',
          title: 'N1',
          artist: 'Nils Frahm',
          album: 'Spaces',
        ),
        const Track(
          id: 'n2',
          title: 'N2',
          artist: 'Nils Frahm',
          album: 'Spaces',
        ),
      ];
      final scores = {
        'a1': 0.95,
        'a2': 0.90,
        'b1': 0.88,
        'b2': 0.85,
        'c1': 0.82,
        'c2': 0.80,
        'n1': 0.78,
        'n2': 0.76,
      };

      final albums = curator.recommendAlbums(
        library: tracks,
        trackAffinityScores: scores,
        playedTrackIds: const {'a1'},
        limit: 3,
      );
      expect(albums.length, 3);
      expect(albums.first.albumTitle, 'Roja');
      // Artist diversity cap (max 2 per artist) ensures Nils Frahm's Spaces appears.
      expect(albums.map((a) => a.albumTitle), contains('Spaces'));
    },
  );
}
