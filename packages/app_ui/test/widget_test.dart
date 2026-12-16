import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart' show Key, Scrollable, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  testWidgets('compact width uses the bottom navigation bar', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tracks = [
      ...PlayerController.demoLibrary,
      for (var i = 0; i < 15; i++)
        Track(
          id: 'extra_$i',
          title: 'Extra $i',
          artist: 'Artist $i',
          album: 'Extra Album ${i % 3}',
          duration: const Duration(minutes: 3),
        ),
    ];
    final controller = PlayerController(libraryTracks: tracks);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.byType(FBottomNavigationBar), findsOneWidget);
    expect(find.byType(FSidebar), findsNothing);
    expect(find.text('Now Playing'), findsNothing);
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Recently Played'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Neon'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neon'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('album_back_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('album_back_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Library').last);
    await tester.pumpAndSettle();
    expect(find.text('Afterimage'), findsOneWidget);
  });

  testWidgets('desktop width uses the sidebar', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tracks = [
      ...PlayerController.demoLibrary,
      for (var i = 0; i < 15; i++)
        Track(
          id: 'extra_$i',
          title: 'Extra $i',
          artist: 'Artist $i',
          album: 'Extra Album ${i % 3}',
          duration: const Duration(minutes: 3),
        ),
    ];
    final controller = PlayerController(libraryTracks: tracks);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.byType(FSidebar), findsOneWidget);
    expect(find.byType(FBottomNavigationBar), findsNothing);
    expect(find.byKey(const Key('desktop_player_bar')), findsOneWidget);
    expect(find.byKey(const Key('desktop_mute_button')), findsOneWidget);
    expect(find.byKey(const Key('desktop_expand_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('desktop_expand_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('close_now_playing')), findsOneWidget);
  });

  testWidgets('desktop player bar does not overflow at 850px width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(850, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tracks = [
      ...PlayerController.demoLibrary,
      for (var i = 0; i < 15; i++)
        Track(
          id: 'extra_$i',
          title: 'Extra $i',
          artist: 'Artist $i',
          album: 'Extra Album ${i % 3}',
          duration: const Duration(minutes: 3),
        ),
    ];
    final controller = PlayerController(libraryTracks: tracks);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('desktop_player_bar')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selecting a track updates the mini player', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tracks = [
      ...PlayerController.demoLibrary,
      for (var i = 0; i < 15; i++)
        Track(
          id: 'extra_$i',
          title: 'Extra $i',
          artist: 'Artist $i',
          album: 'Extra Album ${i % 3}',
          duration: const Duration(minutes: 3),
        ),
    ];
    final controller = PlayerController(libraryTracks: tracks);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Library').last);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Low Tide'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Low Tide'));
    await tester.pumpAndSettle();

    expect(find.text('The Harbour'), findsWidgets);
  });

  testWidgets(
    'tapping mini player opens Now Playing overlay and dismisses cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tracks = [
        ...PlayerController.demoLibrary,
        for (var i = 0; i < 15; i++)
          Track(
            id: 'extra_$i',
            title: 'Extra $i',
            artist: 'Artist $i',
            album: 'Extra Album ${i % 3}',
            duration: const Duration(minutes: 3),
          ),
      ];
      final controller = PlayerController(libraryTracks: tracks);
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('mini_player'), skipOffstage: false),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('mini_player_info')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('mini_player'), skipOffstage: false),
        findsOneWidget,
      );
      expect(find.byKey(const Key('close_now_playing')), findsOneWidget);
      expect(find.byKey(const Key('open_lyrics_sheet')), findsOneWidget);

      await tester.tap(find.byKey(const Key('close_now_playing')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('mini_player'), skipOffstage: false),
        findsOneWidget,
      );
    },
  );

  testWidgets('handles 0x0 initial viewport without layout errors', (
    tester,
  ) async {
    tester.view.physicalSize = Size.zero;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MusicPlayerApp());
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('search and settings destinations are reachable', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tracks = [
      ...PlayerController.demoLibrary,
      for (var i = 0; i < 15; i++)
        Track(
          id: 'extra_$i',
          title: 'Extra $i',
          artist: 'Artist $i',
          album: 'Extra Album ${i % 3}',
          duration: const Duration(minutes: 3),
        ),
    ];
    final controller = PlayerController(libraryTracks: tracks);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search').last);
    await tester.pumpAndSettle();
    expect(find.byType(FTextField), findsOneWidget);

    await tester.enterText(find.byType(FTextField), 'harbour');
    await tester.pumpAndSettle();
    expect(find.text('Low Tide'), findsOneWidget);
    expect(find.text('Afterimage'), findsNothing);

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    expect(find.text('Audio engine'), findsOneWidget);
  });

  testWidgets(
    'Android Back pops Now Playing, Album, Tab, then calls onRootBack',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tracks = [
        ...PlayerController.demoLibrary,
        for (var i = 0; i < 15; i++)
          Track(
            id: 'extra_$i',
            title: 'Extra $i',
            artist: 'Artist $i',
            album: 'Extra Album ${i % 3}',
            duration: const Duration(minutes: 3),
          ),
      ];
      final controller = PlayerController(libraryTracks: tracks);
      addTearDown(controller.dispose);

      var rootBackCount = 0;
      await tester.pumpWidget(
        MusicPlayerApp(
          controller: controller,
          onRootBack: () async => rootBackCount++,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open Now Playing -> Back closes Now Playing
      await tester.tap(find.byKey(const Key('mini_player_info')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('close_now_playing')), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('mini_player'), skipOffstage: false),
        findsOneWidget,
      );
      expect(rootBackCount, 0);

      // 2. Open Album -> Back returns to Home
      await tester.scrollUntilVisible(
        find.text('Neon'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Neon'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('album_back_button')), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('album_back_button')), findsNothing);
      expect(rootBackCount, 0);

      // 3. Switch to Settings -> Back returns to Home
      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();
      expect(find.text('Audio engine'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Albums'), findsOneWidget);
      expect(rootBackCount, 0);

      // 4. Back at root Home -> calls onRootBack
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(rootBackCount, 1);
    },
  );

  testWidgets(
    'Activity Logs is reachable from Settings and is not a shell tab',
    (tester) async {
      tester.view.physicalSize = const Size(400, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tracks = [
        ...PlayerController.demoLibrary,
        for (var i = 0; i < 15; i++)
          Track(
            id: 'extra_$i',
            title: 'Extra $i',
            artist: 'Artist $i',
            album: 'Extra Album ${i % 3}',
            duration: const Duration(minutes: 3),
          ),
      ];
      final controller = PlayerController(libraryTracks: tracks);
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      // The Logs page is not part of the adaptive shell navigation.
      expect(find.byKey(const Key('logs_hero')), findsNothing);

      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_about_tile')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings_about_tile')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('about_view_logs')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('logs_hero')), findsOneWidget);
      expect(find.text('No logs yet'), findsNothing);
    },
  );
}
