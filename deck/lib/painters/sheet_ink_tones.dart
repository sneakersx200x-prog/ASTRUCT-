// The inks a drawing is made of, as meanings and as numbers: no Flutter here.
//
// A file that holds rules and numbers must stay reachable without a widget
// layer, or its guard becomes a promise: this file was part of
// `sheet_marks.dart`, which grew an `import 'dart:ui'` in a later commit for a
// `Color` and took the contrast test down with it in every runner that has no
// Flutter. The colours are 0xAARRGGBB integers and the contrast is arithmetic,
// so they live here; the `Color` and the theme's tokens live in
// `sheet_marks.dart`.
//
// The rule, for whoever adds to this file: no `dart:ui`, no `package:flutter`.
// `test/painters/sheet_ink_purity_test.dart` reads this file and fails if
// either appears.
import 'dart:math' as math;

/// What a mark is made of.
enum SheetInk {
  /// Concrete: the thing being built.
  outline,

  /// A line inside the drawing: the stirrup at the cover, a centre line.
  thin,

  /// Steel in plan: the mesh.
  mesh,

  /// A rule about spacing rather than a member.
  band,

  /// What is cut through, drawn as a hatch.
  hatch,

  /// A bar seen on its end: a filled dot.
  bar,
}
int sheetPaperInkArgb(SheetInk ink) => switch (ink) {
      SheetInk.outline => 0xFF11161C,
      SheetInk.thin => 0xFF666666,
      SheetInk.mesh => 0xFF2E7D32,
      SheetInk.band => 0xFF666666,
      SheetInk.hatch => 0xFF999999,
      SheetInk.bar => 0xFFC62828,
    };
/// The WCAG contrast ratio of two opaque colours, 1.0 to 21.0.
///
/// Here, and not in a test helper, because it is the number that decides
/// whether a drawing is visible: 4.5 is text, 3.0 is a graphical object, and
/// anything near 1.0 is a line that was drawn and cannot be seen.
double contrastRatio(int argbA, int argbB) {
  double channel(int c) {
    final double v = c / 255.0;
    return v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4) as double;
  }

  double luminance(int argb) {
    final int r = (argb >> 16) & 0xFF;
    final int g = (argb >> 8) & 0xFF;
    final int b = argb & 0xFF;
    return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b);
  }

  final double la = luminance(argbA);
  final double lb = luminance(argbB);
  final double hi = math.max(la, lb);
  final double lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}
