// The geometry a sheet is made of, and the layer each piece belongs to.
//
// Ported from the shop-drawing set, where it stopped being one module's private
// vocabulary and became the thing every drawer shares. It holds no drawing: it
// is the words a drawer uses - a point, a layer, a line with a weight and a
// type - so that a plan painter and a detail painter do not each invent their
// own idea of what "concrete" weighs against "steel".
//
// It is here and nothing is converted to it yet. That is deliberate: a drawer
// that keeps painting with Paint directly is not broken by this file existing,
// and a drawer that wants it can take it without waiting for the rest. What the
// file buys is that the second drawer to need a line weight finds one instead
// of picking a number.
//
// The weights are the plot-scale classes a printed sheet uses, in millimetres.
// ISO 128's series runs 0.13, 0.18, 0.25, 0.35, 0.50.

import 'dart:math' as math;

/// Outline and geometry: the heaviest line, and the one the eye lands on first.
const double kPlotOutlineMm = 0.35;

/// Reinforcement: one class below the outline.
const double kPlotReinforcementMm = 0.25;

/// Dimensions, leaders and labels: the thinnest class.
const double kPlotThinMm = 0.13;

/// A cut line, or a boundary that must be found before anything else.
const double kPlotEmphasisMm = 0.50;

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

  /// Something above or behind the cut. Always dashed.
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
  /// cut or a boundary the eye must find first. A step inside the scale, not a
  /// number of its own.
  final bool strong;
  final SheetLayer layer;

  /// The direction of the line, in degrees from +x, for the tests that check
  /// one view against another.
  double get angleDeg => math.atan2(b.y - a.y, b.x - a.x) * 180 / math.pi;

  /// The layer's class on paper, in millimetres. The outline is the heaviest
  /// line, the steel one class below it, the dimensions below that: the eye
  /// reads the shape first and the bars second. Steel heavier than the outline
  /// reads a plate upside down.
  double get weightMm {
    if (strong) {
      // A cut line or a boundary goes to the emphasis class; a bar stays in its
      // own class, because a bar heavier than the outline reads the plate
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
