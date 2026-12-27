/// The paper a drawing is measured on.
///
/// A painter that writes `fontSize: 10` writes ten pixels, and ten pixels is a
/// different size on every screen and on every sheet: at A3 and 300 dpi it is
/// 0.85 mm, a third of the smallest text a shop drawing may carry, and a line
/// 0.5 px wide prints as a hair. The pixel is a screen detail; on paper the
/// unit is the millimetre, and this is the one object that turns one into the
/// other.
///
/// Two sizes are floors, not preferences: text under 2.5 mm on paper cannot be
/// read on site, and a line under 0.18 mm does not survive a plot. A drawing
/// that falls below either is a drawing that was built wrong, so the painter
/// clamps and the test fails.
library;

import 'dart:math' as math;

/// Millimetres to pixels, for the sheet the drawing is going onto.
class DrawingScale {
  const DrawingScale(this.pxPerMm);

  /// A sheet of known width, rendered at a known pixel width. A3 landscape is
  /// 420 mm across; at 300 dpi it is 4961 px.
  factory DrawingScale.forSheet({
    required double widthMm,
    required double px,
  }) =>
      DrawingScale(px / math.max(widthMm, 1e-9));

  /// A3 landscape, the deck's sheet.
  static const double a3WidthMm = 420;
  static const double a3HeightMm = 297;

  /// 300 dpi, the resolution a shop drawing is plotted at.
  static const double printDpi = 300;
  static double pxForMm(double mm) => mm / 25.4 * printDpi;

  /// The smallest text that can be read on site.
  static const double minTextMm = 2.5;

  /// The thinnest line that survives a plot.
  static const double minStrokeMm = 0.18;

  /// The largest text a drawing carries, so a title does not become a poster
  /// when a view is fitted to its own box.
  static const double maxTextMm = 6;

  final double pxPerMm;

  double px(double mm) => mm * pxPerMm;

  /// The same millimetres in PDF points: a point is 1/72 inch, so a millimetre
  /// is 72/25.4 of one. The report draws in points and the painters draw in
  /// pixels; both take their sizes from here, so one sheet has one set of
  /// sizes and not two.
  static double pt(double mm) => mm / 25.4 * 72;

  /// A size a sheet already holds in points, as millimetres - so a call site
  /// that still passes points can be checked against the same floors.
  static double mmOfPt(double pt) => pt * 25.4 / 72;

  /// Text of [mm] on paper, never below [minTextMm] and never above
  /// [maxTextMm]. The clamp is the rule; the assert names the call that asked
  /// for something a sheet cannot carry.
  double textPx(double mm) {
    assert(mm > 0, 'a text height of $mm mm is not a height');
    return px(mm.clamp(minTextMm, maxTextMm));
  }

  /// A line of [mm] on paper, never thinner than [minStrokeMm].
  double strokePx(double mm) => px(math.max(mm, minStrokeMm));

  @override
  bool operator ==(Object other) =>
      other is DrawingScale && other.pxPerMm == pxPerMm;

  @override
  int get hashCode => pxPerMm.hashCode;

  @override
  String toString() => 'DrawingScale(${pxPerMm.toStringAsFixed(3)} px/mm)';
}
