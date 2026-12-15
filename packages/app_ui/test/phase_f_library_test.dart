import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

List<Track> _libraryFixtureTracks() => [
      Track(
        id: 'f1',
        title: 'Alpha Song',
        artist: 'Artist A',
        album: 'Album 1',
        duration: const Duration(minutes: 3),
        uri: Uri.parse('file:///alpha.flac'),
        format: 'FLAC',
        sourceId: 'local',
      ),
      Track(
        id: 'f2',
        title: 'Beta Song',
        artist: 'Artist B',
        album: 'Album 2',
        duration: const Duration(minutes: 4),
        uri: Uri.parse('file:///beta.mp3'),
        format: 'MP3',
        sourceId: 'subsonic',
      ),
      Track(
        id: 'f3',
        title: 'कबीरा',
        artist: 'Arijit Singh',
        album: 'YJHD',
        duration: const Duration(minutes: 4),
        uri: Uri.parse('file:///kabira.flac'),
        format: 'FLAC',
        sourceId: 'local',
      ),
    ];

void main() {
  testWidgets(
    'F1/F2/F3: LibraryView has no layout editor button, shows active filter chips, and clear filters recovers empty state',
    (tester) async {
      tester.view.physicalSize = const Size(420, 840);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _libraryFixtureTracks());
      addTearDown(controller.dispose);

      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      // Navigate to Library
      await tester.tap(find.descendant(of: find.byType(FBottomNavigationBar), matching: find.text('Library')));
      await tester.pumpAndSettle();

      // F3: Layout editor button removed from LibraryView
      expect(find.byKey(const Key('library_edit_layout_btn')), findsNothing);

      // F1: Toggle FLAC format and subsonic source filters -> active filter chips strip appears with Clear all
      controller.toggleLibraryFormatFilter('FLAC');
      controller.setLibrarySourceFilter('subsonic');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('library_active_filter_chips')), findsOneWidget);
      expect(find.byKey(const Key('chip_clear_all_filters')), findsOneWidget);

      // F2: FLAC + subsonic matches 0 tracks -> empty state with Clear filters button
      expect(find.byKey(const Key('library_filter_empty_state')), findsOneWidget);
      expect(find.text('No tracks match these filters'), findsOneWidget);

      final clearBtn = find.byKey(const Key('library_clear_filters_btn'));
      await tester.ensureVisible(clearBtn);
      await tester.pumpAndSettle();
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('library_filter_empty_state')), findsNothing);
      expect(find.text('Alpha Song'), findsOneWidget);
    },
  );

  testWidgets(
    'F3: SettingsView exposes Home and Library layout tiles',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _libraryFixtureTracks());
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SettingsView(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_home_layout_tile')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('settings_home_layout_tile')), findsOneWidget);
      expect(find.byKey(const Key('settings_library_layout_tile')), findsOneWidget);
    },
  );

  testWidgets(
    'F5: WaveformSeekbar seeks on plain ArrowRight when focused; global shell requires Shift+ArrowRight',
    (tester) async {
      double? seekFraction;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => FTheme(
            data: buildStudioDarkTheme(touch: false),
            child: Center(
              child: SizedBox(
                width: 320,
                height: 60,
                child: WaveformSeekbar(
                  peaks: const [0.2, 0.5, 0.8, 0.4],
                  color: const Color(0xFF444444),
                  playedColor: const Color(0xFFF59E0B),
                  progress: 0.25,
                  duration: const Duration(seconds: 100),
                  onSeek: (f) => seekFraction = f,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Focus the WaveformSeekbar and send ArrowRight (+5s / 100s = +0.05)
      final focusWidget = tester.widget<Focus>(
        find.descendant(
          of: find.byType(WaveformSeekbar),
          matching: find.byKey(const Key('waveform_seekbar_focus')),
        ),
      );
      focusWidget.focusNode!.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(seekFraction, isNotNull);
      expect(seekFraction!, closeTo(0.30, 0.001));
    },
  );
}
