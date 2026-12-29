import 'package:app_ui/src/ai_worker_isolate.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_ai/local_ai.dart';

void main() {
  test('AiWorkerIsolate computes albums and warm-starts trainer off the main isolate', () async {
    final worker = AiWorkerIsolate();
    addTearDown(worker.dispose);

    final library = [
      for (var i = 0; i < 60; i++)
        Track(
          id: 't_$i',
          title: 'Track $i',
          artist: 'Artist ${i % 6}',
          album: 'Album ${i % 10}',
          duration: const Duration(minutes: 3),
        ),
    ];

    final trainer = LocalAiTrainer();
    final warmJson = await worker.warmStart(
      trainerJson: trainer.toJson(),
      samples: [
        for (var i = 0; i < 50; i++)
          (
            embedding: List<double>.filled(16, 0.25),
            hourOfDay: 21,
            dayOfWeek: 5,
            completed: true,
            isLiked: i.isEven,
            inPlaylist: false,
          ),
      ],
    );
    final warmed = LocalAiTrainer.fromJson(warmJson);
    expect(warmed.trainedEventCount, 50);

    final albums = await worker.recommendAlbums(
      trainerJson: warmJson,
      library: library,
      playedTrackIds: const {'t_0', 't_1'},
      hourOfDay: 21,
      dayOfWeek: 5,
      mood: MoodFilter.all,
      limit: 6,
    );
    expect(albums, isNotEmpty);
    expect(albums.length, lessThanOrEqualTo(6));
  });
}
