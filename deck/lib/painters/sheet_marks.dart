// What a drawing is made of, before anything draws it.
//
// A drawing in this deck is authored twice: as a picture for the report, and as
// the page's own elements where it prints larger. Two drawings of the same
// member drift the first time one of them changes a number, so the marks are
// built once, in paper millimetres, and both backends read the same list.
//
// The ink is a meaning, not a colour: the mesh is steel, a bar is steel at its
// section, the outline is concrete, a hatch is what is cut through. Each
// backend maps the meaning to its own colours.
import 'dart:math' as math;
import 'dart:ui' show Color;

import '../theme/tokens.dart';

import 'sheet_text_widths.dart';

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

/// Where a label sits relative to the point it is given.
/// Where a label sits relative to the point it is given.
///
/// [centreRight] is the anchor an Arabic label needs: the word starts at its
/// right edge and runs left, so a box anchored on the left drags every word
/// right by its own width. The list is the anchors the sheet actually sets,
/// not a set of alignments for its own sake.
enum SheetLabelAlign { bottomCentre, topCentre, centreLeft, centreRight, centre }

/// One mark on a drawing.
sealed class SheetMark {
  const SheetMark(this.ink);
  final SheetInk ink;
}

class SheetLine extends SheetMark {
  const SheetLine(this.x1, this.y1, this.x2, this.y2, {required SheetInk ink})
      : super(ink);
  final double x1, y1, x2, y2;
}

class SheetRect extends SheetMark {
  const SheetRect(this.x, this.y, this.w, this.h, {required SheetInk ink})
      : super(ink);
  final double x, y, w, h;
}

class SheetCircle extends SheetMark {
  const SheetCircle(this.cx, this.cy, this.r,
      {required SheetInk ink, this.filled = false})
      : super(ink);
  final double cx, cy, r;
  final bool filled;
}

/// One number on the drawing, and where it goes.
class SheetLabel {
  const SheetLabel(
    this.text, {
    required this.x,
    required this.y,
    required this.sizeMm,
    required this.align,
    required this.maxWidthMm,
    this.clearBehind = false,
  });
  final String text;
  final double x, y, sizeMm, maxWidthMm;
  final SheetLabelAlign align;

  /// True when the label must clear what is under it: a number with a line
  /// through it reads as two numbers.
  final bool clearBehind;
}

/// Where a label's box sits on the paper, in millimetres from the top left.
///
/// One conversion, used by every backend. The label's own [SheetLabel.y] is the
/// point it names - the dimension line, the edge it measures - and whether the
/// words sit above or below that point is decided here, once. A page that
/// decides again gets it wrong in the other direction, which is exactly what
/// happened: the picture printed the pad's number under the pad and the page
/// printed it inside it.
({double left, double top, double width, double height}) labelBoxMm(
  SheetLabel l, {
  required double paperW,
}) {
  final double width = l.maxWidthMm > 0 ? l.maxWidthMm : paperW;
  final double left = switch (l.align) {
    SheetLabelAlign.bottomCentre || SheetLabelAlign.topCentre =>
      l.x - width / 2,
    SheetLabelAlign.centreLeft => l.x,
    // Right edge on the point: the label ends where it is anchored.
    SheetLabelAlign.centreRight => l.x - width,
    SheetLabelAlign.centre => l.x - width / 2,
  };
  final double top = switch (l.align) {
    // The words sit above the point they name.
    SheetLabelAlign.bottomCentre => l.y - l.sizeMm,
    // Below it.
    SheetLabelAlign.topCentre => l.y,
    // Centred on it.
    SheetLabelAlign.centreLeft ||
    SheetLabelAlign.centreRight ||
    SheetLabelAlign.centre =>
      l.y - l.sizeMm / 2,
  };
  return (left: left, top: top, width: width, height: l.sizeMm);
}

/// The pen weight of each ink, in paper millimetres. One table, so a picture
/// and a page cannot print the same line at two weights.
double sheetWeightMm(SheetInk ink) => switch (ink) {
      SheetInk.outline => 0.5,
      SheetInk.thin => 0.35,
      SheetInk.mesh => 0.30,
      SheetInk.band => 0.35,
      SheetInk.hatch => 0.20,
      SheetInk.bar => 0.0,
    };

/// The colour of each ink on paper, as 0xAARRGGBB. One table, beside the
/// weights, so a picture and a page cannot print the same line in two colours.
///
/// Paper only. A screen is not white, and the ink that reads on white does not
/// read on a dark surface: `SheetInk.outline` at 0xFF11161C against the dark
/// card (0xFF111113) is a contrast of 1.04 to 1, which is a line drawn and
/// invisible. Each painter takes the screen's own text colour for the outline
/// instead, and this table stays the paper's.
/// The same ink on a screen.
///
/// The paper's inks are chosen for white paper: the mesh's green is 0xFF2E7D32
/// and the band's grey is 0xFF666666, and on the dark card they measured 2.75
/// and 2.2 to 1 - drawn, placed, and barely there. A screen's surface is not
/// paper, so the ink is the theme's, and the theme's colours are the ones the
/// theme measured against its own surface.
Color screenInkFor(SheetInk ink, AppTokens t) => switch (ink) {
      SheetInk.outline => t.text,
      SheetInk.thin => t.muted,
      SheetInk.mesh => t.green,
      SheetInk.band => t.muted,
      SheetInk.hatch => t.faint,
      SheetInk.bar => t.rose,
    };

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

/// The part of the segment (ax, ay) -> (bx, by) inside the rectangle
/// (0, 0, w, h). Liang-Barsky, because the alternative is a clip and a page has
/// no clip to give.
(double, double, double, double) clipToRect(
  double ax,
  double ay,
  double bx,
  double by,
  double w,
  double h,
) {
  double t0 = 0, t1 = 1;
  final double dx = bx - ax;
  final double dy = by - ay;
  for (final (double p, double q) in <(double, double)>[
    (-dx, ax),
    (dx, w - ax),
    (-dy, ay),
    (dy, h - ay),
  ]) {
    if (p == 0) {
      if (q < 0) return (0, 0, 0, 0);
    } else {
      final double r = q / p;
      if (p < 0) {
        if (r > t1) return (0, 0, 0, 0);
        if (r > t0) t0 = r;
      } else {
        if (r < t0) return (0, 0, 0, 0);
        if (r < t1) t1 = r;
      }
    }
  }
  return (ax + t0 * dx, ay + t0 * dy, ax + t1 * dx, ay + t1 * dy);
}

/// A hatch of the rectangle (x, y, w, h) at [stepMm], clipped to it.
List<SheetLine> hatchRect(
  double x,
  double y,
  double w,
  double h, {
  double stepMm = 3,
  SheetInk ink = SheetInk.hatch,
}) {
  final List<SheetLine> out = <SheetLine>[];
  for (double d = -h; d < w + h; d += stepMm) {
    final (double ax, double ay, double bx, double by) =
        clipToRect(d, 0, d - h, h, w, h);
    if (ax == bx && ay == by) continue;
    out.add(SheetLine(x + ax, y + ay, x + bx, y + by, ink: ink));
  }
  return out;
}

/// A dimension's arrow as two lines: a filled head drawn as a stroke is a
/// triangle with a hole, and a page backend has no fill here.
List<SheetLine> arrowHead(double x, double y, double dir, bool horizontal) {
  const double len = 1.6, half = 0.45;
  if (horizontal) {
    return <SheetLine>[
      SheetLine(x, y, x + dir * len, y - half, ink: SheetInk.outline),
      SheetLine(x, y, x + dir * len, y + half, ink: SheetInk.outline),
    ];
  }
  return <SheetLine>[
    SheetLine(x, y, x - half, y + dir * len, ink: SheetInk.outline),
    SheetLine(x, y, x + half, y + dir * len, ink: SheetInk.outline),
  ];
}

/// A horizontal dimension under a drawing: extension lines, the dimension
/// line, an arrow at each end and the number under it.
void addDimH(
  List<SheetMark> marks,
  List<SheetLabel> labels,
  double x1,
  double x2,
  double atY,
  String text, {
  required double paperW,
  required double paperH,
  double textSizeMm = 2.6,
  double arrow = 1.6,
}) {
  const double gap = 1.2, ext = 2.0, edge = 3.0;
  final double y = atY + gap;
  for (final double x in <double>[x1, x2]) {
    marks.add(SheetLine(x, atY + 0.4, x, y + ext, ink: SheetInk.outline));
  }
  marks.add(SheetLine(x1, y, x2, y, ink: SheetInk.outline));
  for (final double x in <double>[x1, x2]) {
    marks.addAll(arrowHead(x, y, x == x1 ? 1 : -1, true));
  }
  // Measured like the vertical one, and kept inside the paper on both axes: a
  // number that hangs off the right edge is the same defect as one that hangs
  // off the bottom.
  final double width = labelTextWidthMm(text, textSizeMm);
  final double mid = (x1 + x2) / 2;
  final double labelX = width / 2 + edge <= paperW
      ? mid.clamp(width / 2 + edge, paperW - edge - width / 2)
      : mid;
  final double below = y + 0.8;
  final bool fitsBelow = below + textSizeMm <= paperH - edge;
  labels.add(SheetLabel(
    text,
    x: labelX,
    y: fitsBelow ? below : atY - gap - textSizeMm,
    sizeMm: textSizeMm,
    align: SheetLabelAlign.topCentre,
    maxWidthMm: width,
  ));
}

/// A vertical dimension beside a drawing.
void addDimV(
  List<SheetMark> marks,
  List<SheetLabel> labels,
  double y1,
  double y2,
  double atX,
  String text, {
  required double paperW,
  double textSizeMm = 2.6,
}) {
  const double gap = 1.2, ext = 2.0, edge = 3.0;
  final double x = atX + gap;
  for (final double y in <double>[y1, y2]) {
    marks.add(SheetLine(atX + 0.4, y, x + ext, y, ink: SheetInk.outline));
  }
  marks.add(SheetLine(x, y1, x, y2, ink: SheetInk.outline));
  for (final double y in <double>[y1, y2]) {
    marks.addAll(arrowHead(x, y, y == y1 ? 1 : -1, false));
  }
  // The words are measured, not given a width to hope with: a dimension whose
  // number prints past the paper edge prints no number at all. Right of the
  // line when it fits, left of it when that is the side with room, and on the
  // line when the drawing fills the sheet.
  final double width = labelTextWidthMm(text, textSizeMm);
  // The gap between the line and its number is set in the type's own size: a
  // 0.8 mm gap is right for 2.6 mm paper type and puts a 3 mm screen number's
  // first glyph under the line.
  final double lead = math.max(0.8, textSizeMm);
  final double right = x + lead + width;
  final double left = atX - gap - width;
  final SheetLabelAlign align;
  final double labelX;
  if (right <= paperW - edge) {
    align = SheetLabelAlign.centreLeft;
    labelX = x + lead;
  } else if (left >= edge) {
    align = SheetLabelAlign.centreLeft;
    labelX = left;
  } else {
    align = SheetLabelAlign.centre;
    labelX = atX;
  }
  labels.add(SheetLabel(
    text,
    x: labelX,
    y: (y1 + y2) / 2,
    sizeMm: textSizeMm,
    align: align,
    maxWidthMm: width,
  ));
}
