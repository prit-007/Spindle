import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/search_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

Widget _wrap(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: FTheme(
    data: buildStudioDarkTheme(touch: true),
    child: Overlay(initialEntries: [OverlayEntry(builder: (_) => child)]),
  ),
);

void main() {
  testWidgets('SearchView filters All, Offline, and Online results', (
    tester,
  ) async {
    final controller = PlayerController(
      tracks: const [
        Track(id: 'l1', sourceId: 'local', title: 'Local Song', artist: 'A'),
      ],
      libraryTracks: const [
        Track(id: 'l1', sourceId: 'local', title: 'Local Song', artist: 'A'),
      ],
      onSearchPlugins: (query) async => const [
        Track(id: 'o1', sourceId: 'audius', title: 'Online Song', artist: 'B'),
      ],
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(SearchView(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text('All'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Online'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), 'Song');
    await tester.pumpAndSettle();

    expect(find.text('Local Song'), findsOneWidget);
    expect(find.text('Online Song'), findsOneWidget);

    await tester.tap(find.text('Offline'));
    await tester.pumpAndSettle();
    expect(find.text('Local Song'), findsOneWidget);
    expect(find.text('Online Song'), findsNothing);

    await tester.tap(find.text('Online'));
    await tester.pumpAndSettle();
    expect(find.text('Online Song'), findsOneWidget);
    expect(find.text('Local Song'), findsNothing);
  });
}
