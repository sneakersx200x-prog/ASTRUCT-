// The closed-form answers the screen checks itself against, computed from the
// inputs that are on the screen and not written beside them.
//
// Every case here is a standard result: the simple beam's P a b / L, the
// cantilever's P a, the fixed-ended beam's w L^2 / 12 and P L / 8, the classic
// coefficients of two and three equal spans under a full uniform load, and the
// three-moment equation for one point load in the first span of an equal-span
// continuous beam. The screen compares the engine with the case that matches
// what the user is looking at, and says by name when no closed form covers it.

import 'dart:math' as math;

import './line_shapes.dart';
import './line_solver.dart';

/// One line of the check: what the closed form gives, what the engine gave.
class CheckRow {
  const CheckRow(this.label, this.reference, this.engine);
  final String label;
  final double reference, engine;

  double get difference => (reference - engine).abs();
}

class ClosedFormCheck {
  const ClosedFormCheck({
    required this.caseKey,
    required this.rows,
    required this.expression,
  });
  final String caseKey;
  final List<CheckRow> rows;

  /// The formula in the app's own symbols, so the reader can see the shape of
  /// the answer and not only its numbers.
  final String expression;

  double get maxDifference =>
      rows.fold<double>(0, (a, r) => math.max(a, r.difference));
  bool get agrees => maxDifference < 1e-6;
}

/// The check for what is on the screen, or null when no closed form covers this
/// shape and this load: a null is said out loud on the screen, never filled with
/// a number from a different case.
ClosedFormCheck? closedFormCheck(
  LineShape shape,
  ShapeLoad load,
  LineSolution solved,
) {
  // A formula is written for one support arrangement. With the supports moved,
  // the engine's answer is for a different structure, and comparing it to the
  // formula would report a failure that belongs to the comparison, not to the
  // engine. No closed form is claimed here.
  if (shape.supportsChanged) return null;
  final l = shape.model.memberLength(shape.path.first);
  final isPoint = load.kind == LoadKind.point;
  final isUniform = load.kind == LoadKind.uniform;
  final p = load.kN;
  final a = load.atM.clamp(0.0, l);
  final b = l - a;
  // The continuous-beam coefficients below are for every span loaded, so the
  // check is only offered when the model actually has every span loaded.
  final allSpansLoaded = shape.path.every(
    (m) => solved.model.loads.any(
      (x) =>
          x is UniformLoad &&
          x.member == m &&
          x.fromM < 1e-9 &&
          (x.toM - shape.model.memberLength(m)).abs() < 1e-9,
    ),
  );

  switch (shape.kind) {
    case LineShapeKind.simple:
      if (isPoint) {
        return ClosedFormCheck(
          caseKey: 'Simple beam, point load',
          expression: 'M = P a b / L,  R = P b / L and P a / L',
          rows: [
            CheckRow(
              'M under the load',
              p * a * b / l,
              solved.at(0, a).momentKNm,
            ),
            CheckRow('Reaction A', p * b / l, solved.reactions[0][1]),
            CheckRow('Reaction B', p * a / l, solved.reactions[1][1]),
          ],
        );
      }
      if (isUniform) {
        return ClosedFormCheck(
          caseKey: 'Simple beam, uniform load',
          expression: 'M = w L² / 8,  R = w L / 2',
          rows: [
            CheckRow(
              'M at midspan',
              p * l * l / 8,
              solved.at(0, l / 2).momentKNm,
            ),
            CheckRow('Reaction A', p * l / 2, solved.reactions[0][1]),
            CheckRow('Reaction B', p * l / 2, solved.reactions[1][1]),
          ],
        );
      }
      if (load.kind == LoadKind.triangular) {
        // Zero at one end and w at the other, over the whole span. The total is
        // wL/2 and the reactions are a third and two thirds of it, the heavier
        // one under the peak. The largest moment is at x = L/sqrt(3) from the
        // zero end and it is wL^2/(9 sqrt(3)) - 23.094 for w = 10 on L = 6,
        // which is the number the test holds.
        final double wl = p * l;
        final double fromZero = l / math.sqrt(3);
        final double xMax = load.peakAtStart ? l - fromZero : fromZero;
        return ClosedFormCheck(
          caseKey: load.peakAtStart
              ? 'Simple beam, triangular load, peak at A'
              : 'Simple beam, triangular load, peak at B',
          expression: 'M = w L² / (9√3),  R = w L / 6 and w L / 3',
          rows: <CheckRow>[
            CheckRow(
              'M at the largest',
              wl * l / (9 * math.sqrt(3)),
              solved.at(0, xMax).momentKNm,
            ),
            CheckRow(
              'Reaction A',
              load.peakAtStart ? wl / 3 : wl / 6,
              solved.reactions[0][1],
            ),
            CheckRow(
              'Reaction B',
              load.peakAtStart ? wl / 6 : wl / 3,
              solved.reactions[1][1],
            ),
          ],
        );
      }
      return null;

    case LineShapeKind.cantilever:
      if (isPoint) {
        return ClosedFormCheck(
          caseKey: 'Cantilever, point load',
          expression: 'M = -P a at the root,  R = P',
          rows: [
            CheckRow('M at the root', -p * a, solved.at(0, 0).momentKNm),
            CheckRow('Reaction', p, solved.reactions[0][1]),
          ],
        );
      }
      if (isUniform) {
        return ClosedFormCheck(
          caseKey: 'Cantilever, uniform load',
          expression: 'M = -w L² / 2 at the root,  R = w L',
          rows: [
            CheckRow(
              'M at the root',
              -p * l * l / 2,
              solved.at(0, 0).momentKNm,
            ),
            CheckRow('Reaction', p * l, solved.reactions[0][1]),
          ],
        );
      }
      return null;

    case LineShapeKind.fixedFixed:
      if (isPoint && (a - l / 2).abs() < 1e-9) {
        return ClosedFormCheck(
          caseKey: 'Fixed-ended beam, point load at midspan',
          expression: 'M = -P L / 8 at each end,  P L / 8 at midspan',
          rows: [
            CheckRow(
              'M at the left end',
              -p * l / 8,
              solved.at(0, 0).momentKNm,
            ),
            CheckRow(
              'M at the right end',
              -p * l / 8,
              solved.at(0, l).momentKNm,
            ),
            CheckRow('M at midspan', p * l / 8, solved.at(0, l / 2).momentKNm),
          ],
        );
      }
      if (isUniform) {
        return ClosedFormCheck(
          caseKey: 'Fixed-ended beam, uniform load',
          expression: 'M = -w L² / 12 at each end,  w L² / 24 at midspan',
          rows: [
            CheckRow(
              'M at the left end',
              -p * l * l / 12,
              solved.at(0, 0).momentKNm,
            ),
            CheckRow(
              'M at the right end',
              -p * l * l / 12,
              solved.at(0, l).momentKNm,
            ),
            CheckRow(
              'M at midspan',
              p * l * l / 24,
              solved.at(0, l / 2).momentKNm,
            ),
          ],
        );
      }
      return null;

    case LineShapeKind.continuous2:
      if (isPoint) {
        // Three-moment on two equal spans with the load in the first:
        // 4 L M_B = -6 I / L, with I = INT M0(x) x dx over the loaded span.
        final i = _integral(l, a, p);
        final mb = -6 * i / (4 * l * l);
        return ClosedFormCheck(
          caseKey: 'Two equal spans, point load in the first',
          expression: 'three-moment: 4 L M_B = -6 I / L',
          rows: [
            CheckRow('M at the middle support', mb, solved.at(0, l).momentKNm),
            CheckRow('Reaction A', p * b / l + mb / l, solved.reactions[0][1]),
            CheckRow(
              'Reaction B',
              p * a / l - 2 * mb / l,
              solved.reactions[1][1],
            ),
            CheckRow('Reaction C', mb / l, solved.reactions[2][1]),
          ],
        );
      }
      if (isUniform && allSpansLoaded) {
        return ClosedFormCheck(
          caseKey: 'Two equal spans, uniform load on both',
          expression: 'M_B = -w L² / 8,  R = 3wL/8, 10wL/8, 3wL/8',
          rows: [
            CheckRow(
              'M at the middle support',
              -p * l * l / 8,
              solved.at(0, l).momentKNm,
            ),
            CheckRow('Reaction A', 3 * p * l / 8, solved.reactions[0][1]),
            CheckRow('Reaction B', 10 * p * l / 8, solved.reactions[1][1]),
            CheckRow('Reaction C', 3 * p * l / 8, solved.reactions[2][1]),
          ],
        );
      }
      return null;

    case LineShapeKind.continuous3:
      if (isPoint) {
        // The same three-moment equation, with the second span unloaded, so
        // L M_B + 4 L M_C = 0 and M_C = -M_B / 4.
        final i = _integral(l, a, p);
        final mb = -6 * i / (3.75 * l * l);
        final mc = -mb / 4;
        return ClosedFormCheck(
          caseKey: 'Three equal spans, point load in the first',
          expression:
              'three-moment: 4L M_B + L M_C = -6 I / L,  L M_B + 4L M_C = 0',
          rows: [
            CheckRow('M at the second support', mb, solved.at(0, l).momentKNm),
            CheckRow('M at the third support', mc, solved.at(1, l).momentKNm),
            CheckRow('Reaction A', p * b / l + mb / l, solved.reactions[0][1]),
            CheckRow(
              'Reaction B',
              (mc - mb) / l + p * a / l - mb / l,
              solved.reactions[1][1],
            ),
            CheckRow(
              'Reaction C',
              (0 - mc) / l - (mc - mb) / l,
              solved.reactions[2][1],
            ),
            CheckRow('Reaction D', -(0 - mc) / l, solved.reactions[3][1]),
          ],
        );
      }
      if (isUniform && allSpansLoaded) {
        return ClosedFormCheck(
          caseKey: 'Three equal spans, uniform load on all',
          expression: 'M_B = M_C = -w L² / 10,  R = 0.4, 1.1, 1.1, 0.4 wL',
          rows: [
            CheckRow(
              'M at the second support',
              -p * l * l / 10,
              solved.at(0, l).momentKNm,
            ),
            CheckRow(
              'M at the third support',
              -p * l * l / 10,
              solved.at(1, l).momentKNm,
            ),
            CheckRow('Reaction A', 0.4 * p * l, solved.reactions[0][1]),
            CheckRow('Reaction B', 1.1 * p * l, solved.reactions[1][1]),
            CheckRow('Reaction C', 1.1 * p * l, solved.reactions[2][1]),
            CheckRow('Reaction D', 0.4 * p * l, solved.reactions[3][1]),
          ],
        );
      }
      return null;

    case LineShapeKind.propped:
      // Fixed at A, roller at B. The three results below are the standard ones
      // for a propped cantilever and were checked against the reference file
      // (C07 and C18) before they were written here: 3wL/8 = 22.5 and
      // -wL^2/8 = -45 for a uniform load on L = 6, w = 10.
      //
      // The shear rows are the two the diagram has: R_A at the fixed end and
      // -R_B at the prop. A point load adds the step's two sides - the cut just
      // left of the load and the cut just right of it - because a single value
      // at a step is neither side of it.
      if (isUniform) {
        final double wl = p * l;
        return ClosedFormCheck(
          caseKey: 'Propped cantilever, uniform load',
          expression: 'R_B = 3 w L / 8,  M_A = -w L² / 8,  R_A = 5 w L / 8',
          rows: <CheckRow>[
            CheckRow('Reaction at the prop', 3 * wl / 8, solved.reactions[1][1]),
            CheckRow('M at the fixed end', -wl * l / 8, solved.at(0, 0).momentKNm),
            CheckRow('Reaction at the fixed end', 5 * wl / 8, solved.reactions[0][1]),
            CheckRow('Shear at the fixed end', 5 * wl / 8, solved.shear[0].maxValue),
            CheckRow('Shear at the prop', -3 * wl / 8, solved.shear[0].minValue),
            CheckRow('M at the prop', 0, solved.at(0, l).momentKNm),
          ],
        );
      }
      if (isPoint) {
        final double rb = p * a * a * (3 * l - a) / (2 * l * l * l);
        final double ma = -p * a * b * (l + b) / (2 * l * l);
        final double ra = p - rb;
        return ClosedFormCheck(
          caseKey: 'Propped cantilever, point load',
          expression: 'R_B = P a² (3L - a) / 2L³,  '
              'M_A = -P a b (L + b) / 2L²,  R_A = P - R_B',
          rows: <CheckRow>[
            CheckRow('Reaction at the prop', rb, solved.reactions[1][1]),
            CheckRow('M at the fixed end', ma, solved.at(0, 0).momentKNm),
            CheckRow('Reaction at the fixed end', ra, solved.reactions[0][1]),
            CheckRow('Shear just left of the load', ra, solved.at(0, a - 1e-9).shearKN),
            CheckRow('Shear just right of the load', ra - p, solved.at(0, a + 1e-9).shearKN),
            CheckRow('Shear at the prop', -rb, solved.shear[0].minValue),
          ],
        );
      }
      if (load.kind == LoadKind.partial) {
        // A uniform load from `atM` for `lengthM`. The prop's reaction is the
        // cantilever's tip deflection under that load over its own flexibility,
        // which reduces to one exact integral - written out here rather than
        // sampled: a quadrature that steps over the load's ends is what put
        // five wrong numbers in the reference file in the first place.
        final double from = load.atM.clamp(0.0, l);
        final double to = (load.atM + load.lengthM).clamp(0.0, l);
        // INT x² (3L - x) dx from a to b = L (b³ - a³) - (b⁴ - a⁴)/4: the 3 of
        // 3L x² cancels against the 3 of x³/3, which is the step that is easy to
        // get wrong and was wrong here until the reference's own number caught
        // it (6.388888888888889 for w = 10 over 2..4 on L = 6).
        final double momentOfLoad =
            l * (to * to * to - from * from * from) -
                (to * to * to * to - from * from * from * from) / 4;
        final double rb = p * momentOfLoad / (2 * l * l * l);
        final double total = p * (to - from);
        final double xBar = (from + to) / 2;
        final double ma = rb * l - total * xBar;
        return ClosedFormCheck(
          caseKey: 'Propped cantilever, partial uniform load',
          expression: 'R_B = w INT x²(3L - x) dx / 2L³,  M_A = R_B L - W x̄',
          rows: <CheckRow>[
            CheckRow('Reaction at the prop', rb, solved.reactions[1][1]),
            CheckRow('M at the fixed end', ma, solved.at(0, 0).momentKNm),
            CheckRow('Reaction at the fixed end', total - rb,
                solved.reactions[0][1]),
          ],
        );
      }
      if (load.kind == LoadKind.moment) {
        // A couple M0 at `atM`. Checked against C18: -3 M0 a (2L - a) / 2L³ is
        // -8.88888888888889 for M0 = 40 at a = 4 on L = 6, and M_A = R_B L + M0
        // is -13.333333333333334 - the reference's own exact rows.
        // The couple is positive counter-clockwise about the member's local
        // axis - the convention `PointMoment` declares, and the one the engine
        // applies. The reference's C18 moment rows are the same case with the
        // couple the other way round: its -8.88888888888889 and
        // -13.333333333333334 are this formula at -M0. The sign is written here
        // once, in the convention the app uses, rather than copied from a case
        // whose generator chose the other.
        final double a0 = load.atM.clamp(0.0, l);
        final double rb = 3 * p * a0 * (2 * l - a0) / (2 * l * l * l);
        final double ma = rb * l - p;
        return ClosedFormCheck(
          caseKey: 'Propped cantilever, applied moment',
          expression: 'R_B = 3 M0 a (2L - a) / 2L³,  M_A = R_B L - M0  (M0 ccw)',
          rows: <CheckRow>[
            CheckRow('Reaction at the prop', rb, solved.reactions[1][1]),
            CheckRow('M at the fixed end', ma, solved.at(0, 0).momentKNm),
            CheckRow('Reaction at the fixed end', -rb, solved.reactions[0][1]),
          ],
        );
      }
      if (load.kind == LoadKind.triangular && load.peakAtStart) {
        // Full intensity at the fixed end, zero at the prop: R_B = w L / 10 and
        // M_A = -w L² / 15, which statics confirms - M_A = R_B L - W x̄ with
        // x̄ = L/3 is -24 for w = 10 on L = 6.
        final double wl = p * l;
        return ClosedFormCheck(
          caseKey: 'Propped cantilever, triangular load, peak at the fixed end',
          expression: 'R_B = w L / 10,  M_A = -w L² / 15',
          rows: <CheckRow>[
            CheckRow('Reaction at the prop', wl / 10, solved.reactions[1][1]),
            CheckRow('M at the fixed end', -wl * l / 15, solved.at(0, 0).momentKNm),
            CheckRow('Reaction at the fixed end', wl / 2 - wl / 10,
                solved.reactions[0][1]),
          ],
        );
      }
      if (load.kind == LoadKind.triangular) {
        // Full intensity at the prop, zero at the fixed end: that is the
        // reference's C18 tri case, and it is the orientation that gives
        // 11wL/40 = 16.5 and -7wL²/120 = -21 for w = 10 on L = 6. Checked
        // against statics too: M_A = R_B L - W x̄ with x̄ = 2L/3 is -21.
        final double wl = p * l;
        return ClosedFormCheck(
          caseKey: 'Propped cantilever, triangular load',
          expression: 'R_B = 11 w L / 40,  M_A = -7 w L² / 120',
          rows: <CheckRow>[
            CheckRow('Reaction at the prop', 11 * wl / 40, solved.reactions[1][1]),
            CheckRow('M at the fixed end', -7 * wl * l / 120, solved.at(0, 0).momentKNm),
            CheckRow('Reaction at the fixed end', wl / 2 - 11 * wl / 40,
                solved.reactions[0][1]),
          ],
        );
      }
      return null;

    case LineShapeKind.overhang:
    case LineShapeKind.truss:
      // A shape this engine has no closed form for. The caller reads the reason
      // from closedFormRefusal() and shows it; a bare null alone would read as
      // "nothing to report", which is a different statement from "not covered".
      return null;
  }
}

/// Why a shape has no closed-form result here, or null when it has one.
///
/// The screen prints this line where the check would be. "No closed form for
/// this shape" is an answer; an empty box is not, because the reader cannot
/// tell it from a formula that returned nothing.
String? closedFormRefusal(LineShapeKind kind) => switch (kind) {
      LineShapeKind.overhang =>
        'no closed form for an overhanging span here: the cantilever result '
            'covers the tail and the three-moment equation covers the spans, '
            'but not the two together. Solve it with the stiffness kernel and '
            'report its own numbers.',
      LineShapeKind.truss =>
        'no closed form for a truss here: a truss member carries axial force '
            'only, so the beam cases do not describe it. See case 19 in '
            'test/reference/structural-cases.json.',
      _ => null,
    };

/// INT M0(x) x dx over one span of length L with a point load P at a from its
/// left end, in closed form: the term the three-moment equation needs.
double _integral(double l, double a, double p) {
  final b = l - a;
  final left = p * b * a * a * a / (3 * l);
  final right =
      p * a / l * (l * (l * l - a * a) / 2 - (l * l * l - a * a * a) / 3);
  return left + right;
}
