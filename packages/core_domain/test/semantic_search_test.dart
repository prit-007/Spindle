import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test(
    'SemanticSearchScorer ranks keyword matches first then embedding neighbors',
    () {
      const tracks = [
        Track(id: 'exact', title: 'Midnight Rain', artist: 'Aurora'),
        Track(id: 'near', title: 'Velvet Highway', artist: 'Mira'),
        Track(id: 'far', title: 'Sunny March', artist: 'Brass Band'),
      ];

      final ranked = SemanticSearchScorer.rank(
        query: 'rain',
        candidates: tracks,
        queryEmbedding: const [1.0, 0.0],
        trackEmbeddings: const {
          'exact': [0.5, 0.5],
          'near': [0.95, 0.31],
          'far': [0.0, 1.0],
        },
      );

      expect(ranked.map((t) => t.id), ['exact', 'near', 'far']);
    },
  );
}
