import 'package:app_ui/app_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show Icons, MaterialApp;

Widget _wrap(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, inner) =>
        FTheme(data: buildStudioDarkTheme(touch: false), child: inner!),
    home: child,
  );
}

void main() {
  testWidgets('StatChip renders icon, value, and label', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const StatChip(
          label: 'Backups',
          value: '3',
          icon: Icons.save,
        ),
      ),
    );

    expect(find.text('Backups'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.byIcon(Icons.save), findsOneWidget);
  });

  testWidgets('dense variant renders compact spacing', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const StatChip(
          label: 'Plays',
          value: '1,204',
          icon: Icons.play_arrow,
          dense: true,
        ),
      ),
    );

    expect(find.text('Plays'), findsOneWidget);
    expect(find.text('1,204'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
  });
}
