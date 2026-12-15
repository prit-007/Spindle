import 'package:core_data/core_data.dart';
import 'package:test/test.dart';

void main() {
  group('LeaseCache', () {
    test(
      'clear removes future lookups but preserves leased values until release',
      () {
        var evictedA = false;
        var evictedB = false;

        final cache = LeaseCache<String, String>();
        cache.put('a', 'bytes-a', onEvict: (_) => evictedA = true);
        cache.put('b', 'bytes-b', onEvict: (_) => evictedB = true);

        final leaseA = cache.acquire('a');
        expect(leaseA, isNotNull);
        expect(leaseA!.value, 'bytes-a');

        cache.clear();

        // Future lookups miss immediately.
        expect(cache.acquire('a'), isNull);
        expect(cache.acquire('b'), isNull);

        // Unleased 'b' is evicted immediately; leased 'a' stays alive until release.
        expect(evictedB, isTrue);
        expect(evictedA, isFalse);

        leaseA.release();
        expect(evictedA, isTrue);
      },
    );
  });

  group('DurationValidator', () {
    test(
      'rejects musically truncated captures and accepts within tolerance',
      () {
        expect(
          DurationValidator.isComplete(
            expected: const Duration(minutes: 3),
            decoded: const Duration(minutes: 2, seconds: 59),
          ),
          isTrue,
        );
        expect(
          DurationValidator.isComplete(
            expected: const Duration(minutes: 3),
            decoded: const Duration(minutes: 1, seconds: 20),
          ),
          isFalse,
        );
        expect(
          DurationValidator.isComplete(
            expected: Duration.zero,
            decoded: const Duration(seconds: 30),
          ),
          isTrue,
        );
      },
    );
  });
}
