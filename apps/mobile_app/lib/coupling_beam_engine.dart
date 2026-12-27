// The coupling beams between coupled shear walls, ECP 203 (2025) cl 6-8-3-7.
//
// Read on the printed page: p.6-93 (PDF 286) and p.6-94 (PDF 287) of the scan
// in docs/references/ecp203-readings.md, offset +193. The clause divides by the
// ratio of the clear span to the total depth, and the two ends of that ratio are
// two different members:
//
//   l_n / h >= 4   the beam behaves as a beam: 6-1-3-8-2 applies to it (أ);
//   l_n / h <= 2   it behaves as a deep link: two crossed sets of diagonal
//                  steel, symmetric about mid-span, per figure 6-44-1 (ب);
//   between        either route is allowed (ج).
//
// Where the diagonals are used (د): each set is at least four bars, anchored per
// 6-2-2-8-3-2, extended into the wall by the development length, and the shear
// it carries is limited by eq [6-66]:
//
//   q_u = (2 A_sd / (b d)) (f_y / gamma_s) sin(alpha) <= 0.7 sqrt(f_cu / gamma_c)
//
// A_sd is the area of ONE diagonal set and alpha is its inclination to the beam
// axis. The 2 is the two crossed sets; a single set read as the pair halves the
// capacity, which is why the field is named oneSet and not diagonalArea.
//
// What this file does not do: the ordinary route's design (6-1-3-8-2) is the
// beam engine's, and the coupling beam does not repeat it - it names the route
// and hands the member over. A member designed twice is two answers.

import 'dart:math' as math;

/// Which route cl 6-8-3-7 gives this beam.
enum CouplingRoute {
  /// l_n/h >= 4: designed as an ordinary beam under 6-1-3-8-2.
  ordinary,

  /// l_n/h <= 2: two crossed sets of diagonal steel, figure 6-44-1.
  diagonals,

  /// 2 < l_n/h < 4: the clause allows either, and the engineer chooses.
  either,
}

/// One coupling beam between two coupled shear walls.
class CouplingBeamInput {
  const CouplingBeamInput({
    required this.clearSpanMm,
    required this.totalDepthMm,
    required this.widthMm,
    required this.fcu,
    required this.fy,
    this.diagonalBarDiameterMm,
    this.diagonalBarsPerSet,
    this.diagonalAngleDeg = 45,
    this.effectiveDepthMm,
    this.gammaS = 1.15,
    this.gammaC = 1.5,
  });

  /// l_n: the clear span between the two wall faces, mm.
  final double clearSpanMm;

  /// h: the beam's total depth, mm. The clause's ratio is against the total
  /// depth, not the effective depth - a ratio taken on d moves the threshold.
  final double totalDepthMm;

  /// b: the beam's width, mm.
  final double widthMm;

  final double fcu;
  final double fy;

  /// The bar of the diagonal set, mm. Null when nobody has said.
  final double? diagonalBarDiameterMm;

  /// Bars in ONE diagonal set. The clause's floor is four.
  final int? diagonalBarsPerSet;

  /// alpha: the diagonal's inclination to the beam axis, degrees.
  final double diagonalAngleDeg;

  /// d: the effective depth, mm. Null when nobody has said, and then eq [6-66]
  /// is not computed: a depth taken as a share of h is a number nobody chose,
  /// and this is a capacity.
  final double? effectiveDepthMm;

  final double gammaS;
  final double gammaC;

  double get ratio => totalDepthMm <= 0 ? double.nan : clearSpanMm / totalDepthMm;

  CouplingRoute get route {
    if (ratio >= 4) return CouplingRoute.ordinary;
    if (ratio <= 2) return CouplingRoute.diagonals;
    return CouplingRoute.either;
  }
}

/// The clause's answer for one coupling beam.
class CouplingBeamResult {
  const CouplingBeamResult({
    required this.ratio,
    required this.route,
    this.qU,
    this.limit,
    this.oneSetAreaMm2,
    this.stops = const [],
    this.notes = const [],
  });

  final double ratio;
  final CouplingRoute route;

  /// Eq [6-66]'s q_u, N/mm². Null when the diagonal route is not taken or an
  /// input it needs is missing.
  final double? qU;

  /// 0.7 sqrt(f_cu / gamma_c), N/mm².
  final double? limit;

  /// A_sd, the area of one diagonal set, mm².
  final double? oneSetAreaMm2;

  /// What stops the answer being an answer. Empty is a computed member.
  final List<String> stops;

  /// What the member is and what it needs, in the clause's own terms.
  final List<String> notes;

  bool get computed => stops.isEmpty && qU != null;

  /// True when eq [6-66]'s limit is what fixes the capacity.
  bool get limitBinds => qU != null && limit != null && qU! > limit!;
}

CouplingBeamResult couplingBeam(CouplingBeamInput i) {
  final stops = <String>[];
  final notes = <String>[];
  final ratio = i.ratio;
  if (!ratio.isFinite || ratio <= 0) {
    return CouplingBeamResult(
      ratio: ratio,
      route: CouplingRoute.ordinary,
      stops: const ['the clear span and the total depth have to be positive'],
    );
  }

  final route = i.route;
  switch (route) {
    case CouplingRoute.ordinary:
      notes.add(
        'l_n/h = ${_n(ratio)} ≥ 4: an ordinary beam, designed under 6-1-3-8-2 '
        '(6-8-3-7 أ, p.6-93). The beam engine is that design; this member does '
        'not repeat it.',
      );
    case CouplingRoute.diagonals:
      notes.add(
        'l_n/h = ${_n(ratio)} ≤ 2: two crossed sets of diagonal steel, '
        'symmetric about mid-span, figure 6-44-1 (6-8-3-7 ب, p.6-93).',
      );
    case CouplingRoute.either:
      notes.add(
        'l_n/h = ${_n(ratio)} is between 2 and 4: the clause allows either '
        'route (6-8-3-7 ج, p.6-94). The diagonals are computed below; the '
        'ordinary route is 6-1-3-8-2.',
      );
  }

  if (route == CouplingRoute.ordinary) {
    return CouplingBeamResult(ratio: ratio, route: route, notes: notes);
  }

  // The diagonal route: every number it needs, or a stop naming the one that is
  // missing. The clause's floor of four bars per set is checked, not assumed.
  final bars = i.diagonalBarsPerSet;
  final dia = i.diagonalBarDiameterMm;
  if (bars == null || dia == null) {
    stops.add(
      'the diagonal steel is not stated: the bar and the number of bars in one '
      'set are what eq [6-66] is computed from',
    );
  } else if (bars < 4) {
    stops.add(
      '$bars bars in a diagonal set: 6-8-3-7 (د) p.6-94 asks for at least four '
      'in each set',
    );
  }
  final d = i.effectiveDepthMm;
  if (d == null || d <= 0) {
    stops.add(
      'the effective depth d is not stated: eq [6-66] is a stress on b·d, and a '
      'depth taken as a share of the total depth is a number nobody chose',
    );
  }
  if (stops.isNotEmpty) {
    return CouplingBeamResult(ratio: ratio, route: route, stops: stops, notes: notes);
  }

  final oneSet = bars! * math.pi * dia! * dia / 4.0; // mm²
  final sinA = math.sin(i.diagonalAngleDeg * math.pi / 180.0);
  final qU = (2 * oneSet / (i.widthMm * d!)) * (i.fy / i.gammaS) * sinA;
  final limit = 0.7 * math.sqrt(i.fcu / i.gammaC);

  notes.add(
    'A_sd (one set) = ${_n(oneSet)} mm², α = ${_n(i.diagonalAngleDeg)}°, '
    'd = ${_n(d)} mm: q_u = ${_n(qU)} N/mm² against 0.7√(f_cu/γ_c) = '
    '${_n(limit)} N/mm² — eq [6-66] p.6-94.',
  );
  if (qU > limit) {
    // A member over the limit is not a design, so it is a stop and not a note:
    // the number is printed with its failure and nothing downstream can take it
    // as a passing member. The engine does not iterate to a bigger bar or a
    // thicker web - that is a choice between a section, a diameter and a bar
    // count, and a schedule that settled one of them itself would be printing
    // an arrangement nobody chose.
    // A stop that names only the failure sends the engineer to a calculator.
    // The way out is in the same equation, so it is computed here: the depth
    // that would carry this steel, and the steel this depth would carry. Which
    // of the two he takes is still his - the member does not choose - but both
    // numbers are given.
    final dRequired = 2 * oneSet * (i.fy / i.gammaS) * sinA / (i.widthMm * limit);
    final steelAllowed = limit * i.widthMm * d! /
        (2 * (i.fy / i.gammaS) * sinA);
    final barsAllowed = steelAllowed / (math.pi * dia * dia / 4.0);
    stops.add(
      'eq [6-66] is exceeded: q_u = ${_n(qU)} N/mm² against a limit of '
      '${_n(limit)} N/mm². What would clear it, from the same equation: with '
      'these $bars bars of T${_n(dia)} the effective depth has to be at least '
      '${_n(dRequired)} mm (it is ${_n(d)} mm), or with d = ${_n(d)} mm one set '
      'may hold at most ${_n(steelAllowed)} mm² of steel, which is '
      '${barsAllowed.toStringAsFixed(1)} bars of T${_n(dia)}. A deeper section '
      'is the route here, because the steel that fits this depth is below the '
      'clause\'s floor of four bars in a set.',
    );
  }
  notes.add(
    'anchorage: 6-2-2-8-3-2, and the diagonals extend into each wall by the '
    'development length (6-8-3-7 د, p.6-94).',
  );

  return CouplingBeamResult(
    ratio: ratio,
    route: route,
    qU: qU,
    limit: limit,
    oneSetAreaMm2: oneSet,
    stops: stops,
    notes: notes,
  );
}

String _n(double v) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  return v.toStringAsFixed(2);
}
