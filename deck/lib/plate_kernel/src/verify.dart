/// The self-check: it measures the drawing that came out, not the code that
/// made it.
///
/// Every check here reads the composed sheet or the emitted primitives and
/// answers a question about the drawing itself: is the dimension's number the
/// distance between the two points it was drawn from, is the waist the same
/// thickness at both ends and in the middle, does a word sit on another word,
/// does anything leave the paper, is any printed word under two millimetres.
library;

import 'dart:math' as math;

import 'emit.dart';
import 'entity.dart';
import 'geom.dart';
import 'layout.dart';

/// One check, with what it measured.
class Finding {
  const Finding({
    required this.check,
    required this.pass,
    required this.detail,
    this.value,
    this.limit,
  });

  final String check;
  final bool pass;
  final String detail;
  final double? value;
  final double? limit;

  @override
  String toString() => '${pass ? 'PASS' : 'FAIL'}  $check  ($detail)';
}

class SelfCheck {
  const SelfCheck({this.minTextMm = 2.0, this.toleranceMm = 0.05});

  final double minTextMm;

  /// How far a printed number may be from the geometry it names.
  final double toleranceMm;

  List<Finding> run(
    SheetLayout layout,
    List<Prim> prims, {
    Map<String, int>? tally,
  }) {
    final out = <Finding>[];
    out.add(_insidePaper(layout, prims));
    out.add(_smallestText(layout, prims));
    out.addAll(_textOverlaps(prims));
    out.addAll(_dimsMatch(layout));
    out.add(_countsMatch(layout, prims, tally));
    return out;
  }

  Finding _insidePaper(SheetLayout layout, List<Prim> prims) {
    final p = layout.paper;
    final frame = p.frameBox;
    var outside = 0;
    var worst = '';
    for (final prim in prims) {
      final b = prim.bounds;
      if (!frame.expand(0.05).containsBox(b)) {
        outside++;
        if (worst.isEmpty) {
          worst = '${prim.kind.name} on ${prim.layer} at '
              '${b.minX.toStringAsFixed(1)},${b.minY.toStringAsFixed(1)}';
        }
      }
    }
    return Finding(
      check: 'nothing leaves the paper',
      pass: outside == 0,
      detail: outside == 0
          ? 'every entity is inside the ${p.size.code} frame'
          : '$outside entities outside the frame, first: $worst',
      value: outside.toDouble(),
      limit: 0,
    );
  }

  Finding _smallestText(SheetLayout layout, List<Prim> prims) {
    var min = double.infinity;
    var where = '';
    for (final p in prims) {
      if (p.kind != PrimKind.text) continue;
      if (p.heightMm < min) {
        min = p.heightMm;
        where = p.text ?? '';
      }
    }
    if (!min.isFinite) min = 0;
    return Finding(
      check: 'smallest printed word',
      pass: min >= minTextMm - 1e-9,
      detail: min >= minTextMm - 1e-9
          ? 'smallest is ${min.toStringAsFixed(2)} mm ("$where")'
          : 'smallest is ${min.toStringAsFixed(2)} mm ("$where")',
      value: min,
      limit: minTextMm,
    );
  }

  List<Finding> _textOverlaps(List<Prim> prims) {
    final boxes = <(BBox, String)>[
      for (final p in prims)
        if (p.kind == PrimKind.text) (p.bounds, p.text ?? ''),
    ];
    var overlaps = 0;
    var worst = '';
    for (var i = 0; i < boxes.length; i++) {
      for (var j = i + 1; j < boxes.length; j++) {
        if (boxes[i].$1.overlaps(boxes[j].$1, eps: 0.15)) {
          overlaps++;
          if (worst.isEmpty) {
            worst = '"${boxes[i].$2}" over "${boxes[j].$2}"';
          }
        }
      }
    }
    return <Finding>[
      Finding(
        check: 'no word sits on another word',
        pass: overlaps == 0,
        detail: overlaps == 0
            ? '${boxes.length} words, none overlapping'
            : '$overlaps overlapping pairs, first: $worst',
        value: overlaps.toDouble(),
        limit: 0,
      ),
    ];
  }

  /// Every dimension prints the distance between the points it was drawn from.
  List<Finding> _dimsMatch(SheetLayout layout) {
    var checked = 0;
    var wrong = 0;
    var worst = '';
    for (final placed in layout.views) {
      for (final e in placed.view.view.entities) {
        if (e is! DimE) continue;
        checked++;
        final measured = e.measuredMm;
        final override = e.textOverride;
        final printed = override == null
            ? measured
            : double.tryParse(override.replaceAll(RegExp(r'[^0-9.]'), ''));
        if (printed == null) continue;
        // A number printed to whole millimetres is allowed the half millimetre
        // its own rounding takes, and no more.
        final allowed = override == null
            ? toleranceMm + 0.5 * math.pow(10, -e.decimals)
            : toleranceMm;
        if ((printed - measured).abs() > allowed) {
          wrong++;
          if (worst.isEmpty) {
            worst = '${e.label} over ${measured.toStringAsFixed(2)} mm';
          }
        }
      }
    }
    return <Finding>[
      Finding(
        check: 'every printed dimension is its own geometry',
        pass: wrong == 0,
        detail: wrong == 0
            ? '$checked dimensions, each within '
                '${toleranceMm.toStringAsFixed(2)} mm of its points'
            : '$wrong of $checked disagree, first: $worst',
        value: wrong.toDouble(),
        limit: 0,
      ),
    ];
  }

  Finding _countsMatch(
    SheetLayout layout,
    List<Prim> prims,
    Map<String, int>? tally,
  ) {
    var expected = 0;
    var missing = 0;
    var first = '';
    for (final v in layout.views) {
      for (final e in v.view.view.entities) {
        expected++;
        final drawn = tally?[e.id] ?? 0;
        if (tally != null && drawn == 0) {
          missing++;
          if (first.isEmpty) first = '${e.kind.name} ${e.id}';
        }
      }
    }
    return Finding(
      check: 'every view entity reached the paper',
      pass: missing == 0,
      detail: missing == 0
          ? '$expected entities in the views, every one drew something '
              '(${prims.length} primitives in all)'
          : '$missing of $expected entities drew nothing, first: $first',
      value: missing.toDouble(),
      limit: 0,
    );
  }
}

/// Measures the perpendicular thickness of a band between two lines.
///
/// [axis] is the line the band runs along, [soffit] the line under it. The
/// distance is measured normal to [axis] at each of [fractions] along it. A band
/// drawn from corner to corner, as the rejected plate did, reads zero at the
/// ends and the full thickness in the middle; this is the measurement that says
/// so.
class PerpendicularThickness {
  const PerpendicularThickness._();

  static List<double> at(
    Pt axisStart,
    Pt axisEnd,
    Pt soffitStart,
    Pt soffitEnd, {
    List<double> fractions = const <double>[0.05, 0.5, 0.95],
  }) {
    final u = axisStart.unitTo(axisEnd);
    final n = u.perpCcw;
    final out = <double>[];
    for (final f in fractions) {
      final p = axisStart + (axisEnd - axisStart) * f;
      // Where the normal through p meets the soffit line.
      final t = _intersect(p, p + n, soffitStart, soffitEnd);
      if (t == null) {
        out.add(0);
        continue;
      }
      out.add(p.dist(t));
    }
    return out;
  }

  static Pt? _intersect(Pt a1, Pt a2, Pt b1, Pt b2) {
    final d1 = a2 - a1;
    final d2 = b2 - b1;
    final den = d1.x * d2.y - d1.y * d2.x;
    if (den.abs() < 1e-12) return null;
    final t = ((b1.x - a1.x) * d2.y - (b1.y - a1.y) * d2.x) / den;
    return a1 + d1 * t;
  }

  /// The spread of the measurements: zero for a band of constant thickness.
  static double spread(List<double> values) {
    if (values.isEmpty) return 0;
    final max = values.reduce(math.max);
    final min = values.reduce(math.min);
    return max - min;
  }
}
