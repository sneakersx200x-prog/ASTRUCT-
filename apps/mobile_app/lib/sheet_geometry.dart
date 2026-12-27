// The geometry a sheet is made of, and the layer each piece belongs to.
//
// This file holds no drawing of its own: it is the vocabulary every drawer in
// the app shares. It lived inside stair_drawings.dart, where a painter for a
// column or a beam could not find it and wrote its own - two definitions of one
// thing, which is how a bar and a dimension line end up the same weight.
//
// The weights are the plot-scale classes of design/line_weights.dart, so a
// sheet drawn here and a sheet drawn on screen cannot disagree about which line
// is the outline and which is the steel.

import 'dart:math' as math;

import 'design/line_weights.dart';

class SheetPoint {
  const SheetPoint(this.x, this.y);
  final double x, y;

  SheetPoint operator +(SheetPoint o) => SheetPoint(x + o.x, y + o.y);
  SheetPoint operator -(SheetPoint o) => SheetPoint(x - o.x, y - o.y);
  SheetPoint scaled(double k) => SheetPoint(x * k, y * k);
  double get length => math.sqrt(x * x + y * y);
  SheetPoint get unit {
    final l = length;
    return l < 1e-9 ? const SheetPoint(0, 0) : SheetPoint(x / l, y / l);
  }

  @override
  String toString() => '(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)})';
}

/// What a piece of geometry is, so a drawer can put it on the right layer and
/// in the right colour without guessing from its weight.
enum SheetLayer {
  /// Steel: the bars, and only the bars.
  rebar,

  /// Concrete: outlines, soffits, steps.
  concrete,

  /// Something above or behind the cut: the third flight over the first, the
  /// slab's top face under the steps. Always dashed.
  hidden,

  /// Dimension lines and their ticks.
  dim,

  /// A label.
  text,

  /// An arrow or a leader: direction, a note pointing at something.
  annotation,
}

/// A line on a sheet.
class SheetSeg {
  const SheetSeg(
    this.a,
    this.b, {
    this.dashed = false,
    this.strong = false,
    this.layer = SheetLayer.concrete,
  });
  final SheetPoint a, b;
  final bool dashed;

  /// Heavier than the layer's own class, never lighter: an edge that carries a
  /// cut or a boundary the eye must find first. It is a step inside the scale,
  /// not a number of its own.
  final bool strong;
  final SheetLayer layer;

  /// The direction of the line, in degrees from +x, for the tests that check
  /// one view against another.
  double get angleDeg => math.atan2(b.y - a.y, b.x - a.x) * 180 / math.pi;

  /// The layer's class on paper, in millimetres. The outline is the heaviest
  /// line, the steel one class below it, the dimensions and the labels below
  /// that: the eye reads the shape first and the bars second, which is the
  /// order a drawing is read in. Steel heavier than the outline reads the plate
  /// upside down.
  double get weightMm {
    if (strong) {
      // A cut line or a boundary goes to the emphasis class; a bar stays in
      // its own class, because a bar heavier than the outline reads the plate
      // upside down.
      return layer == SheetLayer.rebar
          ? kPlotReinforcementMm
          : kPlotEmphasisMm;
    }
    return switch (layer) {
      SheetLayer.concrete => kPlotOutlineMm,
      SheetLayer.rebar => kPlotReinforcementMm,
      SheetLayer.hidden => kPlotReinforcementMm,
      SheetLayer.dim => kPlotThinMm,
      SheetLayer.text => kPlotThinMm,
      SheetLayer.annotation => kPlotThinMm,
    };
  }

  String get lineType => dashed ? 'DASHED' : 'CONTINUOUS';
}

enum SheetAlign { left, centre, right }
