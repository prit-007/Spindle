import 'dart:ui' show Size;

enum WindowSizeClass { compact, medium, expanded, large, extraLarge }

WindowSizeClass windowSizeClassFor(double width) => switch (width) {
  < 600 => WindowSizeClass.compact,
  < 840 => WindowSizeClass.medium,
  < 1200 => WindowSizeClass.expanded,
  < 1600 => WindowSizeClass.large,
  _ => WindowSizeClass.extraLarge,
};

/// Aspect-aware layout classification so rotated phones (`shortestSide < 600`,
/// e.g. `844x390`, `915x412`, `780x360`) never get misclassified as desktop.
enum ConsoleLayoutClass { compactPortrait, compactLandscape, tablet, desktop }

ConsoleLayoutClass consoleLayoutClassFor(Size size) {
  if (size.width > size.height && size.shortestSide < 480) {
    return ConsoleLayoutClass.compactLandscape;
  }
  if (size.shortestSide < 600) {
    return ConsoleLayoutClass.compactPortrait;
  }
  if (size.width >= 1200) {
    return ConsoleLayoutClass.desktop;
  }
  return ConsoleLayoutClass.tablet;
}
