import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

List<Track> _sampleTracks() => [
  for (var i = 0; i < 30; i++)
    Track(
      id: 't$i',
      title: 'Track $i',
      artist: 'Artist ${i % 5}',
      album: 'Album ${i % 3}',
      duration: const Duration(minutes: 3),
      uri: Uri.parse('file:///track_$i.flac'),
    ),
  Track(
    id: 'radio_1',
    title: 'SomaFM Groove Salad',
    artist: 'SomaFM',
    album: 'Live Radio',
    duration: Duration.zero,
    uri: Uri.parse('https://ice1.somafm.com/groovesalad-128-mp3'),
    isLiveStream: true,
  ),
];

void main() {
  testWidgets(
    'A1: compact shell renders exactly 4 bottom nav items (Home, Library, Search, Settings)',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      final navBar = tester.widget<FBottomNavigationBar>(
        find.byType(FBottomNavigationBar),
      );
      expect(navBar.children.length, 4);
      expect(
        find.descendant(
          of: find.byType(FBottomNavigationBar),
          matching: find.text('Home'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(FBottomNavigationBar),
          matching: find.text('Library'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(FBottomNavigationBar),
          matching: find.text('Search'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(FBottomNavigationBar),
          matching: find.text('Settings'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(FBottomNavigationBar),
          matching: find.text('Radio'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(FBottomNavigationBar),
          matching: find.text('Plugins'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'A1: command palette Radio and Plugins actions navigate to RadioScreen and PluginsView',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      // Open command palette via Ctrl+K
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();

      expect(find.text('Open Radio'), findsOneWidget);
      await tester.tap(find.text('Open Radio'));
      await tester.pumpAndSettle();
      expect(find.byType(RadioScreen), findsOneWidget);

      // Open command palette again and go to Plugins
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byType(CommandPaletteDialog),
          matching: find.byType(EditableText),
        ),
        'plugins',
      );
      await tester.pumpAndSettle();

      expect(find.text('Open Plugins'), findsOneWidget);
      await tester.tap(find.text('Open Plugins'));
      await tester.pumpAndSettle();
      expect(find.byType(PluginsView), findsOneWidget);
    },
  );

  testWidgets(
    'A1: SearchView includes Stations scope that shows live radio stations',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Search').last);
      await tester.pumpAndSettle();

      expect(find.text('Stations'), findsOneWidget);
      await tester.tap(find.text('Stations'));
      await tester.pumpAndSettle();

      expect(find.text('SomaFM Groove Salad'), findsOneWidget);
    },
  );

  testWidgets(
    'A2: desktop sidebar has 4 primary items plus collapsible Sources & Stations groups and arrow-key navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byType(FSidebar), findsOneWidget);
      expect(find.byKey(const Key('sidebar_sources_toggle')), findsOneWidget);
      expect(find.byKey(const Key('sidebar_stations_toggle')), findsOneWidget);
      expect(find.byKey(const Key('sidebar_item_plugins')), findsOneWidget);
      expect(find.byKey(const Key('sidebar_item_radio')), findsOneWidget);

      // Collapse Sources & Stations groups
      await tester.tap(find.byKey(const Key('sidebar_sources_toggle')));
      await tester.tap(find.byKey(const Key('sidebar_stations_toggle')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('sidebar_item_plugins')), findsNothing);
      expect(find.byKey(const Key('sidebar_item_radio')), findsNothing);

      // Expand again
      await tester.tap(find.byKey(const Key('sidebar_sources_toggle')));
      await tester.tap(find.byKey(const Key('sidebar_stations_toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sidebar_item_plugins')), findsOneWidget);
      expect(find.byKey(const Key('sidebar_item_radio')), findsOneWidget);

      // Arrow-key navigation moves focus between sidebar items
      final homeItem = find.byKey(const Key('sidebar_item_home'));
      final libraryItem = find.byKey(const Key('sidebar_item_library'));
      final homeFocusNode = tester.widget<FSidebarItem>(homeItem).focusNode!;
      homeFocusNode.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      final libraryFocusNode = tester
          .widget<FSidebarItem>(libraryItem)
          .focusNode!;
      expect(libraryFocusNode.hasFocus, isTrue);
    },
  );

  testWidgets(
    'A3: Settings -> About -> View logs route works and Activity Logs is not directly in Settings',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();

      expect(find.text('Activity Logs'), findsNothing);

      final aboutTile = find.byKey(const Key('settings_about_tile'));
      final scrollableState = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(SettingsView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      scrollableState.position.jumpTo(scrollableState.position.maxScrollExtent);
      await tester.pumpAndSettle();
      await tester.ensureVisible(aboutTile);
      await tester.pumpAndSettle();
      await tester.tap(aboutTile);
      await tester.pumpAndSettle();

      expect(find.byType(AboutView), findsOneWidget);
      expect(find.textContaining('libmpv'), findsOneWidget);
      expect(find.byKey(const Key('about_export_diagnostics')), findsOneWidget);
      expect(find.byKey(const Key('about_view_logs')), findsOneWidget);

      await tester.tap(find.byKey(const Key('about_view_logs')));
      await tester.pumpAndSettle();

      expect(find.byType(LogsView), findsOneWidget);
    },
  );

  testWidgets(
    'A4: LibraryView preserves scroll position when switching to Search and back',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _sampleTracks());
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Library').last);
      await tester.pumpAndSettle();

      final libraryScrollable = find
          .descendant(
            of: find.byType(LibraryView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.drag(libraryScrollable, const Offset(0, -300));
      await tester.pumpAndSettle();

      final scrolledOffset = tester
          .state<ScrollableState>(libraryScrollable)
          .position
          .pixels;
      expect(scrolledOffset, greaterThan(100));

      await tester.tap(find.text('Search').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Library').last);
      await tester.pumpAndSettle();

      final restoredOffset = tester
          .state<ScrollableState>(libraryScrollable)
          .position
          .pixels;
      expect(restoredOffset, closeTo(scrolledOffset, 1.0));
    },
  );
}
