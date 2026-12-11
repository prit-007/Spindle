import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PlayerController tracks isNowPlayingVisible and notifies listenable', () {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    final changes = <bool>[];
    controller.nowPlayingVisibleListenable.addListener(() {
      changes.add(controller.nowPlayingVisibleListenable.value);
    });

    expect(controller.isNowPlayingVisible, isFalse);

    controller.setNowPlayingVisible(true);
    expect(controller.isNowPlayingVisible, isTrue);

    controller.setNowPlayingVisible(true); // idempotent
    controller.setNowPlayingVisible(false);
    expect(controller.isNowPlayingVisible, isFalse);
    expect(changes, [true, false]);
  });

  testWidgets(
    'AdaptiveShell toggles controller.isNowPlayingVisible on open and close',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final track = Track(
        id: 't1',
        title: 'Night Drive',
        artist: 'Kavinsky',
        album: 'OutRun',
        duration: const Duration(minutes: 3),
        uri: Uri.parse('file:///night.flac'),
      );
      final controller = PlayerController(tracks: [track]);
      addTearDown(controller.dispose);

      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      expect(controller.isNowPlayingVisible, isFalse);

      await tester.tap(
        find.descendant(
          of: find.byType(MiniPlayer),
          matching: find.text('Night Drive'),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.isNowPlayingVisible, isTrue);

      await tester.tap(find.byKey(const Key('close_now_playing')));
      await tester.pumpAndSettle();
      expect(controller.isNowPlayingVisible, isFalse);
    },
  );
}
