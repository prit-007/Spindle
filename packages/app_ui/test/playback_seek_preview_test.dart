import 'package:app_ui/src/playback_seek_preview.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlaybackSeekPreview', () {
    test('is idle until a scrub begins', () {
      final preview = PlaybackSeekPreview();
      addTearDown(preview.dispose);

      expect(preview.value, isNull);
      expect(preview.isScrubbing, isFalse);
    });

    test('begin sets the finger position and notifies listeners', () {
      final preview = PlaybackSeekPreview();
      addTearDown(preview.dispose);
      var notifications = 0;
      preview.addListener(() => notifications++);

      preview.begin(const Duration(seconds: 12));

      expect(preview.value, const Duration(seconds: 12));
      expect(preview.isScrubbing, isTrue);
      expect(notifications, 1);
    });

    test('update is ignored before a scrub begins', () {
      final preview = PlaybackSeekPreview();
      addTearDown(preview.dispose);

      preview.update(const Duration(seconds: 5));

      expect(preview.value, isNull);
    });

    test('update tracks the finger during a scrub', () {
      final preview = PlaybackSeekPreview();
      addTearDown(preview.dispose);

      preview
        ..begin(const Duration(seconds: 3))
        ..update(const Duration(seconds: 9));

      expect(preview.value, const Duration(seconds: 9));
    });

    test('commit returns the final position and clears preview', () {
      final preview = PlaybackSeekPreview();
      addTearDown(preview.dispose);

      preview.begin(const Duration(seconds: 7));

      expect(preview.commit(), const Duration(seconds: 7));
      expect(preview.value, isNull);
      expect(preview.isScrubbing, isFalse);
    });

    test('cancel clears without committing', () {
      final preview = PlaybackSeekPreview();
      addTearDown(preview.dispose);

      preview
        ..begin(const Duration(seconds: 4))
        ..cancel();

      expect(preview.value, isNull);
      expect(preview.isScrubbing, isFalse);
    });

    test('clamps a negative finger position to zero', () {
      final preview = PlaybackSeekPreview();
      addTearDown(preview.dispose);

      preview.begin(const Duration(seconds: -2));

      expect(preview.value, Duration.zero);
    });

    test('hold keeps preview until playback reaches target', () {
      final preview = PlaybackSeekPreview();
      addTearDown(preview.dispose);

      preview.begin(const Duration(seconds: 10));
      preview.update(const Duration(seconds: 20));
      preview.hold(const Duration(seconds: 20));

      expect(preview.value, const Duration(seconds: 20));
      expect(preview.isHeld, isTrue);

      // old position before seek lands - keep holding
      preview.resolveIfReached(const Duration(seconds: 10));
      expect(preview.value, const Duration(seconds: 20));

      // seek landed
      preview.resolveIfReached(const Duration(seconds: 20));
      expect(preview.value, isNull);
      expect(preview.isHeld, isFalse);
    });

    test('cancel clears a held preview', () {
      final preview = PlaybackSeekPreview();
      addTearDown(preview.dispose);

      preview.hold(const Duration(seconds: 20));
      preview.cancel();

      expect(preview.value, isNull);
      expect(preview.isHeld, isFalse);
    });
  });
}
