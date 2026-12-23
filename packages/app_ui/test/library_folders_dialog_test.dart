import 'package:app_ui/app_ui.dart';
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
}
