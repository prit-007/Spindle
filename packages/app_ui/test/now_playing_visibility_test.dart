import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Track _track() => Track(
  id: 't1',
  title: 'Night Drive',
  artist: 'Kavinsky',
  album: 'OutRun',
  duration: const Duration(minutes: 3),
  uri: Uri.parse('file:///night.flac'),
);

void _phoneSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpShell(WidgetTester tester) async {
  final controller = PlayerController(tracks: [_track()]);
  addTearDown(controller.dispose);
  await tester.pumpWidget(MusicPlayerApp(controller: controller));
  await tester.pumpAndSettle();
}

Future<void> _openNowPlaying(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(MiniPlayer),
      matching: find.text('Night Drive'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test(
    'PlayerController tracks isNowPlayingVisible and notifies listenable',
    () {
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
    },
  );

  testWidgets(
    'AdaptiveShell toggles controller.isNowPlayingVisible on open and close',
    (tester) async {
      _phoneSurface(tester);
      await _pumpShell(tester);

      final controller = tester
          .widget<MusicPlayerApp>(find.byType(MusicPlayerApp))
          .controller!;
      expect(controller.isNowPlayingVisible, isFalse);

      await _openNowPlaying(tester);
      expect(controller.isNowPlayingVisible, isTrue);

      await tester.tap(find.byKey(const Key('close_now_playing')));
      await tester.pumpAndSettle();
      expect(controller.isNowPlayingVisible, isFalse);
    },
  );

  testWidgets(
    'closing Now Playing keeps offstage tabs frozen until the pop transition '
    'finishes',
    (tester) async {
      _phoneSurface(tester);
      await _pumpShell(tester);

      final controller = tester
          .widget<MusicPlayerApp>(find.byType(MusicPlayerApp))
          .controller!;
      await _openNowPlaying(tester);
      expect(controller.isNowPlayingVisible, isTrue);

      final tabTicker = find.byKey(
        const Key('shell_tab_ticker_0'),
        skipOffstage: false,
      );
      expect(tester.widget<TickerMode>(tabTicker).enabled, isFalse);

      // Start the pop, then advance only part of the reverse transition.
      await tester.tap(find.byKey(const Key('close_now_playing')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      expect(
        controller.isNowPlayingVisible,
        isTrue,
        reason: 'visibility must flip only after the pop animation completes',
      );
      expect(
        tester.widget<TickerMode>(tabTicker).enabled,
        isFalse,
        reason: 'offstage tab tickers must stay gated while popping',
      );

      await tester.pumpAndSettle();
      expect(controller.isNowPlayingVisible, isFalse);
      expect(tester.widget<TickerMode>(tabTicker).enabled, isTrue);
    },
  );
}
