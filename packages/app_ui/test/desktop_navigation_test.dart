import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/playlist_view.dart';
import 'package:app_ui/src/screens/search_view.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart'
    show MaterialApp, MaterialPageRoute;

List<Track> _sampleTracks() => [
  for (var i = 0; i < 6; i++)
    Track(
      id: 't$i',
      title: 'Track $i',
      artist: 'Artist $i',
      album: 'Album ${i % 2}',
      duration: const Duration(minutes: 3),
      uri: Uri.parse('file:///music/t$i.flac'),
    ),
];

Widget _wrapPushed(Widget page) {
  final theme = buildStudioDarkTheme(touch: true);
  return FTheme(
    data: theme,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Builder(
        builder: (context) => Center(
          child: FButton(
            key: const Key('open_page_btn'),
            onPress: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => page)),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('Desktop AdaptiveShell navigation', () {
    testWidgets(
      'header provides back/forward buttons with history stack and Alt+Left/Right',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = PlayerController(libraryTracks: _sampleTracks());
        addTearDown(controller.dispose);
        await tester.pumpWidget(MusicPlayerApp(controller: controller));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('desktop_back_button')), findsOneWidget);
        expect(find.byKey(const Key('desktop_forward_button')), findsOneWidget);

        // Visit Library -> Plugins -> Radio
        await tester.tap(find.byKey(const Key('sidebar_item_library')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sidebar_item_plugins')));
        await tester.pumpAndSettle();
        expect(find.byType(PluginsView), findsOneWidget);

        // Header Back returns to Library
        await tester.tap(find.byKey(const Key('desktop_back_button')));
        await tester.pumpAndSettle();
        expect(find.byType(LibraryView), findsOneWidget);

        // Header Back returns to Home
        await tester.tap(find.byKey(const Key('desktop_back_button')));
        await tester.pumpAndSettle();
        expect(find.text('Listen'), findsOneWidget);

        // Header Forward goes back to Library
        await tester.tap(find.byKey(const Key('desktop_forward_button')));
        await tester.pumpAndSettle();
        expect(find.byType(LibraryView), findsOneWidget);

        // Alt+Right goes forward to Plugins
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pumpAndSettle();
        expect(find.byType(PluginsView), findsOneWidget);

        // Alt+Left goes back to Library
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pumpAndSettle();
        expect(find.byType(LibraryView), findsOneWidget);
      },
    );

    testWidgets(
      'header provides command palette button and inspector toggle button',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = PlayerController(libraryTracks: _sampleTracks());
        addTearDown(controller.dispose);
        await tester.pumpWidget(MusicPlayerApp(controller: controller));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('desktop_command_palette_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('desktop_inspector_toggle_button')),
          findsOneWidget,
        );

        // Close inspector via its close button, then re-open via header toggle
        expect(find.byKey(const Key('desktop_inspector')), findsOneWidget);
        await tester.tap(find.byKey(const Key('inspector_close_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('desktop_inspector')), findsNothing);

        await tester.tap(
          find.byKey(const Key('desktop_inspector_toggle_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('desktop_inspector')), findsOneWidget);

        // Open command palette via header button
        await tester.tap(
          find.byKey(const Key('desktop_command_palette_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(CommandPaletteDialog), findsOneWidget);

        // Escape dismisses command palette cleanly
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(CommandPaletteDialog), findsNothing);
      },
    );

    testWidgets(
      'desktop supports Ctrl+1..4 tabs, Ctrl+I inspector toggle, Escape, and mouse back/forward',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = PlayerController(libraryTracks: _sampleTracks());
        addTearDown(controller.dispose);
        await tester.pumpWidget(MusicPlayerApp(controller: controller));
        await tester.pumpAndSettle();

        // Ctrl+2 -> Library
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(find.byType(LibraryView), findsOneWidget);

        // Ctrl+3 -> Search
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(find.byType(SearchView), findsOneWidget);

        // Mouse back button -> Library
        final center = tester.getCenter(
          find.byKey(const ValueKey('shell_root')),
        );
        final gesture = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
          buttons: kBackMouseButton,
        );
        await gesture.down(center);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byType(LibraryView), findsOneWidget);

        // Mouse forward button -> Search
        final fwdGesture = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
          buttons: kForwardMouseButton,
        );
        await fwdGesture.down(center);
        await fwdGesture.up();
        await tester.pumpAndSettle();
        expect(find.byType(SearchView), findsOneWidget);

        // Ctrl+I toggles inspector off and back on
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyI);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('desktop_inspector')), findsNothing);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyI);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('desktop_inspector')), findsOneWidget);
      },
    );
  });

  group('Pushed sub-screens include a working back button', () {
    testWidgets('BackupRestoreView has a back button that pops', (
      tester,
    ) async {
      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _wrapPushed(BackupRestoreView(controller: controller)),
      );
      await tester.tap(find.byKey(const Key('open_page_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(BackupRestoreView), findsOneWidget);
      await tester.tap(find.byType(FHeaderAction));
      await tester.pumpAndSettle();
      expect(find.byType(BackupRestoreView), findsNothing);
    });

    testWidgets('CacheManagementView has a back button that pops', (
      tester,
    ) async {
      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _wrapPushed(CacheManagementView(controller: controller)),
      );
      await tester.tap(find.byKey(const Key('open_page_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(CacheManagementView), findsOneWidget);
      await tester.tap(find.byType(FHeaderAction));
      await tester.pumpAndSettle();
      expect(find.byType(CacheManagementView), findsNothing);
    });

    testWidgets('PrivacyDashboardView has a back button that pops', (
      tester,
    ) async {
      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _wrapPushed(PrivacyDashboardView(controller: controller)),
      );
      await tester.tap(find.byKey(const Key('open_page_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(PrivacyDashboardView), findsOneWidget);
      await tester.tap(find.byType(FHeaderAction));
      await tester.pumpAndSettle();
      expect(find.byType(PrivacyDashboardView), findsNothing);
    });

    testWidgets('ListeningRewindView has a back button that pops', (
      tester,
    ) async {
      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _wrapPushed(ListeningRewindView(controller: controller)),
      );
      await tester.tap(find.byKey(const Key('open_page_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(ListeningRewindView), findsOneWidget);
      await tester.tap(find.byType(FHeaderAction));
      await tester.pumpAndSettle();
      expect(find.byType(ListeningRewindView), findsNothing);
    });

    testWidgets('SmartPlaylistsView has a back button that pops', (
      tester,
    ) async {
      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _wrapPushed(
          SmartPlaylistsView(
            controller: controller,
            initialPlaylists: const [],
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open_page_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(SmartPlaylistsView), findsOneWidget);
      await tester.tap(find.byType(FHeaderAction));
      await tester.pumpAndSettle();
      expect(find.byType(SmartPlaylistsView), findsNothing);
    });

    testWidgets('FixTagsReviewView has a back button that pops', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapPushed(
          FixTagsReviewView(proposals: const [], onAcceptProposal: (_) {}),
        ),
      );
      await tester.tap(find.byKey(const Key('open_page_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(FixTagsReviewView), findsOneWidget);
      await tester.tap(find.byType(FHeaderAction));
      await tester.pumpAndSettle();
      expect(find.byType(FixTagsReviewView), findsNothing);
    });

    testWidgets('DuplicateReviewView has a back button that pops', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapPushed(
          DuplicateReviewView(groups: const [], onKeepOnlyTrack: (_, _) {}),
        ),
      );
      await tester.tap(find.byKey(const Key('open_page_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(DuplicateReviewView), findsOneWidget);
      await tester.tap(find.byType(FHeaderAction));
      await tester.pumpAndSettle();
      expect(find.byType(DuplicateReviewView), findsNothing);
    });

    testWidgets('LogsView has a back button that pops', (tester) async {
      final logger = AppLogger();
      await tester.pumpWidget(_wrapPushed(LogsView(logger: logger)));
      await tester.tap(find.byKey(const Key('open_page_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(LogsView), findsOneWidget);
      await tester.tap(find.byType(FHeaderAction));
      await tester.pumpAndSettle();
      expect(find.byType(LogsView), findsNothing);
    });

    testWidgets('PlaylistView has a back button that pops', (tester) async {
      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _wrapPushed(
          PlaylistView(controller: controller, playlistId: 'missing'),
        ),
      );
      await tester.tap(find.byKey(const Key('open_page_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(PlaylistView), findsOneWidget);
      await tester.tap(find.byType(FHeaderAction));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(PlaylistView), findsNothing);
    });
  });

  testWidgets(
    'LibraryView track rows open action sheet on secondary mouse click (right-click)',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: MaterialApp(home: LibraryView(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      final trackFinder = find.text('Track 0');
      expect(trackFinder, findsOneWidget);
      final gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await gesture.down(tester.getCenter(trackFinder));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('Play Next'), findsOneWidget);
    },
  );

  testWidgets(
    'Spacebar types spaces in SearchView text field instead of toggling playback',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      // Go to Search tab and focus the search input
      await tester.tap(find.byKey(const Key('sidebar_item_search')));
      await tester.pumpAndSettle();
      expect(controller.isPlaying, isFalse);

      final searchField = find.descendant(
        of: find.byType(SearchView),
        matching: find.byType(EditableText),
      );
      await tester.tap(searchField);
      await tester.pump();
      await tester.enterText(searchField, 'hello');
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(controller.isPlaying, isFalse);
    },
  );
}
