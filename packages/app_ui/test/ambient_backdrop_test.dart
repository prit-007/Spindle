import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/ambient_backdrop.dart';

Widget _wrap(Widget child) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(data: buildStudioDarkTheme(touch: true), child: child),
  );
}

void main() {
  testWidgets(
    'tint veil stays translucent so the mesh reads below the artwork',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 360,
            height: 640,
            child: AmbientBackdrop(
              tint: Color(0xFF3A6EA5),
              baseColor: Color(0xFF0B0D12),
              isPlaying: false,
            ),
          ),
        ),
      );
      await tester.pump();

      final veil = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      final decoration = veil.decoration! as BoxDecoration;
      final gradient = decoration.gradient! as LinearGradient;

      expect(gradient.colors, hasLength(3));
      expect(gradient.colors.last.a, lessThan(0.6));
      expect(gradient.colors.first.a, lessThan(0.6));
    },
  );
}
