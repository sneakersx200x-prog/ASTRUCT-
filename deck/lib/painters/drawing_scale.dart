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

/// The scale a drawing is drawn at: how many millimetres of paper one
/// millimetre of the model becomes.
///
/// It is a value, not a comment: a sheet that says `1:20` and is drawn at 1:18
/// is a sheet a man scales a dimension off and builds it wrong. Held in the
/// type, it is printed on the sheet and it decides the fit, so the two cannot
/// disagree.
class PaperScale {
  const PaperScale(this.paperPerModel);

  /// 1:[n] - one millimetre of paper for [n] of the model.
  factory PaperScale.oneTo(double n) => PaperScale(1 / n);

  final double paperPerModel;

  /// The scale as a sheet writes it, with the trade's own steps: 1:1, 1:2, 1:5,
  /// 1:10, 1:20, 1:25, 1:50, 1:100.
  String get label {
    final double n = 1 / paperPerModel;
    final String v = n == n.roundToDouble()
        ? n.toStringAsFixed(0)
        : n.toStringAsFixed(1);
    return '1:$v';
  }

  @override
  bool operator ==(Object other) =>
      other is PaperScale && other.paperPerModel == paperPerModel;

  @override
  int get hashCode => paperPerModel.hashCode;

  @override
  String toString() => label;
}

/// Millimetres to pixels, for the sheet the drawing is going onto.
class DrawingScale {
  const DrawingScale(this.pxPerMm, {this.scale, double? paperPxPerMm})
    : paperPxPerMm = paperPxPerMm ?? pxPerMm;

  /// A sheet with a declared scale: the drawing is drawn at [scale], so a model
  /// millimetre is `sheetPxPerMm * scale.paperPerModel` pixels and nothing has
  /// to be fitted to the box.
  factory DrawingScale.onSheet({
    required double widthMm,
    required double px,
    required PaperScale scale,
  }) {
    final double sheetPxPerMm = px / math.max(widthMm, 1e-9);
    return DrawingScale(
      sheetPxPerMm * scale.paperPerModel,
      scale: scale,
      paperPxPerMm: sheetPxPerMm,
    );
  }

  /// A sheet of known width, rendered at a known pixel width. A3 landscape is
  /// 420 mm across; at 300 dpi it is 4961 px.
  factory DrawingScale.forSheet({
    required double widthMm,
    required double px,
  }) =>
      DrawingScale(px / math.max(widthMm, 1e-9));

  /// A4 portrait, the page a view takes on its own.
  static const double a4WidthMm = 210;
  static const double a4HeightMm = 297;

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

  /// Pixels per millimetre of the **model** - what a point on the drawing is
  /// measured in.
  final double pxPerMm;

  /// Pixels per millimetre of **paper** - what a pen weight, a text height and
  /// a margin are measured in.
  ///
  /// The two are not the same number on a scaled sheet, and treating them as
  /// one is what made the drawings pale: at 1:30 a 0.18 mm pen came out at
  /// 0.07 px, because the pen weight was multiplied by the model's scale
  /// instead of the paper's. A drawing drawn with hairlines prints as a ghost,
  /// and a ghost sheet is a rejected sheet.
  final double paperPxPerMm;

  /// The scale this drawing is at, when it has one. Null means the drawing was
  /// fitted to the space it was given and its scale is whatever came out.
  final PaperScale? scale;

  /// The scale as a sheet writes it, or null when there is none to write.
  String? get scaleLabel => scale?.label;

  /// A **paper** millimetre in pixels: the unit every pen weight, text height
  /// and margin on a sheet is written in.
  double px(double mm) => mm * paperPxPerMm;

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
      other is DrawingScale &&
      other.pxPerMm == pxPerMm &&
      other.paperPxPerMm == paperPxPerMm &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(pxPerMm, paperPxPerMm, scale);

  @override
  String toString() =>
      'DrawingScale(${pxPerMm.toStringAsFixed(3)} px/model-mm, '
      '${paperPxPerMm.toStringAsFixed(3)} px/paper-mm'
      '${scale == null ? '' : ', ${scale!.label}'})';
}
