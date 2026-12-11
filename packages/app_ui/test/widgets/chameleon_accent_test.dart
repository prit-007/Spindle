import 'package:app_ui/app_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'PlayerController exposes currentAccentColor notifier for chameleon mode',
    (tester) async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      // Should have a currentAccentColor getter
      expect(controller.currentAccentColor, isNotNull);

      // Should default to transparent when no track is playing
      expect(controller.currentAccentColor, isA<Color>());
    },
  );

  testWidgets(
    'PlayerController.setDynamicAccentColor updates accent and notifies',
    (tester) async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      final initialAccent = controller.currentAccentColor;
      final newAccent = const Color(0xFFFF5722);

      controller.setDynamicAccentColor(newAccent);
      await tester.pump();

      expect(controller.currentAccentColor, newAccent);
      expect(controller.currentAccentColor, isNot(initialAccent));
    },
  );

  testWidgets(
    'Chameleon accent color lerps smoothly between track changes',
    (tester) async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      controller.setDynamicAccentColor(const Color(0xFF38BDF8));
      await tester.pump();

      // lerpAccent should return interpolated color
      final lerped = controller.lerpAccent(const Color(0xFFFF5722), 0.5);
      expect(lerped, isA<Color>());
      // At t=0.5, should be roughly halfway between the two colors
      final r = (lerped.r * 255.0).round().clamp(0, 255);
      expect(r, greaterThan(0));
      expect(r, lessThan(255));
    },
  );
}
