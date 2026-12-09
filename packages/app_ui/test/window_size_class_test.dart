import 'package:flutter_test/flutter_test.dart';

import 'package:app_ui/src/window_size_class.dart';

void main() {
  test('maps widths to Material 3 window size classes', () {
    expect(windowSizeClassFor(320), WindowSizeClass.compact);
    expect(windowSizeClassFor(599), WindowSizeClass.compact);
    expect(windowSizeClassFor(600), WindowSizeClass.medium);
    expect(windowSizeClassFor(839), WindowSizeClass.medium);
    expect(windowSizeClassFor(840), WindowSizeClass.expanded);
    expect(windowSizeClassFor(1199), WindowSizeClass.expanded);
    expect(windowSizeClassFor(1200), WindowSizeClass.large);
    expect(windowSizeClassFor(1600), WindowSizeClass.extraLarge);
  });
}
