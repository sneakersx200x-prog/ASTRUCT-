import 'dart:math' as math;

import '../geom.dart';

/// A bar drawn from its own geometry: legs and the turn at each joint.
///
/// There is no shape number here and no shape table. The code does not number
/// its shapes (checked: Table 4-7 on p.4-52 is the correction factor α for the
/// bar end, not a shape library), and a number we invented would sit on the
/// plate looking like it came from the code. So the plate draws the bar: the
/// fitter looks at the sketch and bends.
///
/// The geometry is the detailing engine's own - the legs it already adds up for
/// the cut length, and the angle it already turns the bar through. Nothing here
/// measures a bar the engine did not measure.
class BarShape {
  const BarShape({
    required this.legsMm,
    required this.turnsDeg,
    this.bendRadiusMm,
  });

  /// Straight legs, in the order the bar runs.
  final List<double> legsMm;

  /// The turn at the end of each leg but the last: positive is a turn towards
  /// the bar's left as it runs, negative towards its right. A crank turns up at
  /// the first kink and back down at the second, so its turns are +θ and -θ.
  final List<double> turnsDeg;

  /// The internal bend radius, when the detailing engine worked one out.
  final double? bendRadiusMm;

  /// A bar can be drawn when it has legs and a turn for every joint between
  /// them.
  bool get drawable =>
      legsMm.isNotEmpty &&
      legsMm.every((l) => l > 0) &&
      turnsDeg.length == legsMm.length - 1;

  /// The straight run, end to end: what the sketch's proportions come from.
  double get runMm => legsMm.fold<double>(0, (a, b) => a + b);
}

/// A drawn bar: the polyline, and the box it was fitted into.
class ShapeSketch {
  const ShapeSketch({
    required this.points,
    required this.widthMm,
    required this.heightMm,
    required this.mmPerMm,
  });

  /// The bar's centre line in millimetres, starting at (0,0) inside the box.
  final List<Pt> points;

  /// The box the sketch occupies.
  final double widthMm, heightMm;

  /// Millimetres of paper per millimetre of bar. The sketch is a symbol, not a
  /// scale drawing: the cut length is printed beside it, and the sketch says
  /// how much it was shrunk so nobody measures it.
  final double mmPerMm;

  bool get isFitted => mmPerMm < 1;
}

/// Why a bar has no sketch. This is a gap in the detailing data and it is said
/// in those words - never `no code reference`, which would blame the code for a
/// number the design did not carry.
class SketchProblem {
  const SketchProblem(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

/// The result of asking for a sketch: one of the two, never both.
class SketchOrProblem {
  const SketchOrProblem.sketch(this.sketch) : problem = null;
  const SketchOrProblem.problem(this.problem) : sketch = null;

  final ShapeSketch? sketch;
  final SketchProblem? problem;

  bool get hasSketch => sketch != null;
}

/// Draws [shape] inside [widthMm] by [heightMm], keeping its own angles.
///
/// The bar starts at the left and runs right; the box is filled in one
/// direction and the other is centred. Angles are never changed to make a bar
/// fit: a bar drawn with a shallower crank is a bar bent to a different angle.
SketchOrProblem sketchBar(
  BarShape shape, {
  required double widthMm,
  required double heightMm,
}) {
  if (!shape.drawable) {
    return SketchOrProblem.problem(SketchProblem(
        'the detailing data does not carry this bar\'s legs and turns: '
        '${shape.legsMm.length} legs, ${shape.turnsDeg.length} turns'));
  }
  var p = const Pt(0, 0);
  var dir = 0.0; // radians, +x
  final pts = <Pt>[p];
  for (var i = 0; i < shape.legsMm.length; i++) {
    p = p + Pt(math.cos(dir) * shape.legsMm[i], math.sin(dir) * shape.legsMm[i]);
    pts.add(p);
    if (i < shape.turnsDeg.length) dir += shape.turnsDeg[i] * math.pi / 180;
  }
  final xs = pts.map((q) => q.x);
  final ys = pts.map((q) => q.y);
  final minX = xs.reduce(math.min), maxX = xs.reduce(math.max);
  final minY = ys.reduce(math.min), maxY = ys.reduce(math.max);
  final w = maxX - minX, h = maxY - minY;
  // One scale for both axes: the angles stay the bar's own.
  final s = math.min(
    w > 0 ? widthMm / w : double.infinity,
    h > 0 ? heightMm / h : double.infinity,
  );
  final scale = s.isFinite ? s : 1.0;
  // Centre the drawing in the box.
  final dx = (widthMm - w * scale) / 2 - minX * scale;
  final dy = (heightMm - h * scale) / 2 - minY * scale;
  final drawn = [for (final q in pts) Pt(q.x * scale + dx, q.y * scale + dy)];
  return SketchOrProblem.sketch(ShapeSketch(
    points: drawn,
    widthMm: widthMm,
    heightMm: heightMm,
    mmPerMm: scale,
  ));
}

/// The bar's own geometry, from what the detailing engine already carries.
///
/// [breakdown] is the engine's own sum for the cut length - `639 + 2722 + 639 +
/// 2 x 6.3`. The plain terms are the legs; a `k x v` term is a bend allowance
/// and is not a leg, so it is not drawn as one.
///
/// [shape] is the bend the bar actually has. A role is not a shape: a bar that
/// distributes load is still straight or cranked, and the role is printed in
/// words beside it.
BarShape? shapeFromDetailing({
  required String shape,
  required String? breakdown,
  required double slopeDeg,
}) {
  final legs = _legs(breakdown);
  final s = shape.trim().toLowerCase();
  if (s.contains('crank')) {
    if (legs.length != 3) return null;
    return BarShape(
      legsMm: legs,
      // Up the slope at the first kink, back level at the second.
      turnsDeg: [slopeDeg, -slopeDeg],
    );
  }
  if (legs.isEmpty) return null;
  if (legs.length == 1) return BarShape(legsMm: legs, turnsDeg: const []);
  return null;
}

/// The plain millimetre terms of a breakdown, in order.
List<double> _legs(String? breakdown) {
  if (breakdown == null) return const [];
  final out = <double>[];
  for (final part in breakdown.split('+')) {
    final t = part.trim();
    if (t.isEmpty) continue;
    if (RegExp(r'[x×]').hasMatch(t)) continue; // a bend allowance, not a leg
    final v = double.tryParse(t);
    if (v != null) out.add(v);
  }
  return out;
}
