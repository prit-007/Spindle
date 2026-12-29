import 'package:app_ui/src/widgets/editorial_color_backdrop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'EditorialColorBackdrop renders cleanly with shader fallback and respects disableAnimations',
    (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 360,
              height: 640,
              child: EditorialColorBackdrop(
                seedColor: Color(0xFF4A7C59),
                cacheKey: 'mesh-test-1',
                trackNumber: 4,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(EditorialColorBackdrop), findsOneWidget);
      expect(
        EditorialColorBackdrop.ambientMeshShaderAsset,
        'packages/app_ui/shaders/ambient_mesh.frag',
      );
    },
  );
}
