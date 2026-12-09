import 'package:app_ui/app_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('MusicPlayerApp renders shell', (tester) async {
    await tester.pumpWidget(const MusicPlayerApp());
    await tester.pumpAndSettle();

    expect(find.byType(MusicPlayerApp), findsOneWidget);
    expect(find.text('YOUR COLLECTION'), findsOneWidget);
  });
}
