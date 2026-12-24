import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

void main() {
  testWidgets(
    'LibraryFoldersDialog lists folders, adds/removes a folder, and triggers rescan',
    (tester) async {
      final folders = <String>['/home/alice/Music'];
      var rescans = 0;

      final controller = PlayerController(
        libraryFolders: List.of(folders),
        onAddLibraryFolder: (path) async {
          folders.add(path);
          return List.of(folders);
        },
        onRemoveLibraryFolder: (path) async {
          folders.remove(path);
          return List.of(folders);
        },
        onRescanLibrary: () async {
          rescans += 1;
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: MaterialApp(
            home: Builder(
              builder: (context) => Center(
                child: FButton(
                  key: const Key('open_folders_btn'),
                  onPress: () => LibraryFoldersDialog.show(
                    context,
                    controller: controller,
                  ),
                  child: const Text('Manage'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_folders_btn')));
      await tester.pumpAndSettle();

      expect(find.text('/home/alice/Music'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('library_folder_input')),
        '/mnt/flac',
      );
      await tester.tap(find.byKey(const Key('library_folder_add_btn')));
      await tester.pumpAndSettle();

      expect(find.text('/mnt/flac'), findsOneWidget);
      expect(controller.libraryFolders, ['/home/alice/Music', '/mnt/flac']);

      await tester.tap(find.byKey(const Key('library_folder_rescan_btn')));
      await tester.pumpAndSettle();
      expect(rescans, 1);

      await tester.tap(find.byKey(const Key('library_folder_remove_0')));
      await tester.pumpAndSettle();
      expect(controller.libraryFolders, ['/mnt/flac']);
    },
  );

  testWidgets('LibraryFoldersDialog Browse button adds picked native folder', (
    tester,
  ) async {
    final folders = <String>['/home/alice/Music'];
    final controller = PlayerController(
      libraryFolders: List.of(folders),
      onAddLibraryFolder: (path) async {
        folders.add(path);
        return List.of(folders);
      },
      onRemoveLibraryFolder: (path) async {
        folders.remove(path);
        return List.of(folders);
      },
      onBrowseLibraryFolder: () async => '/media/ssd/Lossless',
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      FTheme(
        data: buildStudioDarkTheme(touch: true),
        child: MaterialApp(
          home: Builder(
            builder: (context) => Center(
              child: FButton(
                key: const Key('open_folders_btn'),
                onPress: () =>
                    LibraryFoldersDialog.show(context, controller: controller),
                child: const Text('Manage'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_folders_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('library_folder_browse_btn')), findsOneWidget);
    await tester.tap(find.byKey(const Key('library_folder_browse_btn')));
    await tester.pumpAndSettle();

    expect(controller.libraryFolders, [
      '/home/alice/Music',
      '/media/ssd/Lossless',
    ]);
    expect(find.text('/media/ssd/Lossless'), findsOneWidget);
  });

  testWidgets(
    'LibraryFoldersDialog manages excluded folders tab and updates controller',
    (tester) async {
      final excluded = <String>['/home/alice/Music/Samples'];
      final controller = PlayerController(
        libraryFolders: const ['/home/alice/Music'],
        excludedFolders: List.of(excluded),
        onAddExcludedFolder: (path) async {
          excluded.add(path);
          return List.of(excluded);
        },
        onRemoveExcludedFolder: (path) async {
          excluded.remove(path);
          return List.of(excluded);
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: MaterialApp(
            home: Builder(
              builder: (context) => Center(
                child: FButton(
                  key: const Key('open_folders_btn'),
                  onPress: () => LibraryFoldersDialog.show(
                    context,
                    controller: controller,
                  ),
                  child: const Text('Manage'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_folders_btn')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('folders_tab_excluded')));
      await tester.pumpAndSettle();

      expect(find.text('/home/alice/Music/Samples'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('library_folder_input')),
        '/storage/emulated/0/WhatsApp/Media/WhatsApp Audio',
      );
      await tester.tap(find.byKey(const Key('library_folder_add_btn')));
      await tester.pumpAndSettle();

      expect(controller.excludedFolders, [
        '/home/alice/Music/Samples',
        '/storage/emulated/0/WhatsApp/Media/WhatsApp Audio',
      ]);

      await tester.tap(find.byKey(const Key('library_folder_remove_0')));
      await tester.pumpAndSettle();
      expect(controller.excludedFolders, [
        '/storage/emulated/0/WhatsApp/Media/WhatsApp Audio',
      ]);
    },
  );

  testWidgets('LibraryView exposes Refresh and Folders buttons in header', (
    tester,
  ) async {
    var rescans = 0;
    var foldersOpened = 0;
    final controller = PlayerController(
      libraryTracks: [
        Track(
          id: 't1',
          title: 'Track 1',
          artist: 'Artist 1',
          duration: const Duration(minutes: 3),
          uri: Uri.parse('file:///music/t1.flac'),
        ),
      ],
      onRescanLibrary: () async {
        rescans += 1;
      },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      FTheme(
        data: buildStudioDarkTheme(touch: false),
        child: MaterialApp(
          home: LibraryView(
            controller: controller,
            onPickFolders: () => foldersOpened += 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final refreshBtn = find.byKey(const Key('library_refresh_btn'));
    final foldersBtn = find.byKey(const Key('library_folders_btn'));
    expect(refreshBtn, findsOneWidget);
    expect(foldersBtn, findsOneWidget);

    await tester.tap(refreshBtn);
    await tester.pumpAndSettle();
    expect(rescans, 1);

    await tester.tap(foldersBtn);
    await tester.pumpAndSettle();
    expect(foldersOpened, 1);
  });
}
