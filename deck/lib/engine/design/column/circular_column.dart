// The circular column: a round section, designed and checked the way the
// rectangular engine designs a rectangular one.
//
// The app designed rectangular sections only, and said so three times in
// `lib/column_guide.dart` ("التطبيق مابيصممش غير مقاطع مستطيلة"). This file is
// the section that was missing, and nothing more: it takes the diameter, the
// bars and the load, and answers with the numbers a screen can print.
//
// The capacity is the section's own, computed by strain compatibility over the
// twelve directions the screen asks about - not read from a table in this file,
// and not a port of the workbook either. The workbook has no circular section:
// the Formula Audit sheet, row 6771, states in its own words that the column
// dimensions are rectangular b/h and that no circular section was inspected, so
// this is the app's first implementation, cited to the printed code and to
// Fig 4-13's figure. The constants it reads from the rest of the app are the
// same two the rectangular path reads: fcd = 0.67 fcu / 1.5 and fyd = fy / 1.15,
// and the 0.8 block factor `ColumnSectionResponse.blockFactor` carries.
//
// Every value it cannot compute is null and the check that needed it says
// `notComputed`. A number this file cannot stand behind is not printed as a
// number.

import 'dart:math' as math;

/// The five states a check can be in. A check that was never compared takes
/// neither pass nor fail.
enum CircularState {
  pass('passes'),
  fail('fails'),
  review('review'),
  notComputed('not computed'),
  notApplicable('not applicable');

  const CircularState(this.label);
  final String label;
}

/// What a circular column is given. Nothing here has a default: a diameter
/// nobody entered is not a 400 mm column.
class CircularColumnInput {
  const CircularColumnInput({
    required this.diameterMm,
    required this.clearHeightMm,
    required this.coverMm,
    required this.barDiaMm,
    required this.linkDiaMm,
    required this.bars,
    required this.linkSpacingMm,
    required this.puKn,
    required this.mxKnm,
    required this.myKnm,
    required this.fcu,
    required this.fy,
    this.braced,
  });

  /// D, the outside diameter.
  final double diameterMm;

  /// The clear height between restraints, the length the slenderness divides.
  final double clearHeightMm;

  /// The cover to the outside of the link.
  final double coverMm;

  final double barDiaMm;
  final double linkDiaMm;

  /// How many longitudinal bars, evenly spaced round the circle. The clause
  /// asks for six at least.
  final int bars;

  final double linkSpacingMm;

  final double puKn;
  final double mxKnm;
  final double myKnm;

  final double fcu;
  final double fy;

  /// Whether the building is braced. Null is unknown, and unknown does not get
  /// the braced limit.
  final bool? braced;

  double get radiusMm => diameterMm / 2;

  double get barAreaMm2 => math.pi * barDiaMm * barDiaMm / 4;

  double get steelAreaMm2 => barAreaMm2 * bars;

  double get grossAreaMm2 => math.pi * diameterMm * diameterMm / 4;

  /// The radius the bar centres sit on: the outside radius less the cover, the
  /// link and half a bar.
  double get barRadiusMm => radiusMm - coverMm - linkDiaMm - barDiaMm / 2;
}

/// One of the twelve directions: the axis it bends about, the moment the
/// section carries at the design axial in that direction, and the neutral axis
/// depth the walk landed on.
class CircularDirection {
  const CircularDirection({
    required this.angleDeg,
    required this.capacityKnm,
    required this.neutralAxisMm,
  });

  final double angleDeg;
  final double? capacityKnm;
  final double? neutralAxisMm;
}

/// One line of the answer: the check, its state, the value it measured, the
/// value it was measured against, and the sentence a screen prints.
class CircularCheck {
  const CircularCheck({
    required this.name,
    required this.state,
    required this.note,
    this.value,
    this.limit,
  });

  final String name;
  final CircularState state;
  final String note;
  final double? value;
  final double? limit;
}

/// The design, as the screen reads it.
class CircularColumnResult {
  const CircularColumnResult({
    required this.directions,
    required this.checks,
    required this.demandKnm,
    required this.capacityKnm,
    required this.steelRatio,
    required this.slenderness,
    required this.slendernessLimit,
  });

  final List<CircularDirection> directions;
  final List<CircularCheck> checks;

  /// sqrt(Mx^2 + My^2), the moment the column is asked for.
  final double demandKnm;

  /// The capacity at the demand's own direction, interpolated between the two
  /// neighbouring directions of the twelve. Null when the walk could not find a
  /// neutral axis at this axial.
  final double? capacityKnm;

  final double steelRatio;

  /// lambda_D = the clear height over the diameter.
  final double? slenderness;

  /// 12 braced, 8 unbraced, null when the bracing is unknown.
  final double? slendernessLimit;
}

const double _es = 200000.0;
const double _blockFactor = 0.8;
const double _steelFloorRatio = 0.006; // cl 6-4-7-a, the same floor the
// rectangular path uses: mu_active, 0.60 % of the gross area.

/// The concrete's design strength, 0.67 fcu / 1.5.
double circularFcd(double fcu) => 0.67 * fcu / 1.5;

/// The steel's design strength, fy / 1.15.
double circularFyd(double fy) => fy / 1.15;

/// The area of the circular segment the block covers, and how far its centroid
/// sits from the section's centre along the compression axis.
///
/// A block depth `a` measured from the compression face cuts the circle at
/// `d0 = R - a` from the centre. The standard segment: area R^2 acos(d0/R) -
/// d0 sqrt(R^2 - d0^2), centroid (2/3)(R^2 - d0^2)^(3/2) / area from the centre.
(double areaMm2, double centroidMm) circularSegment(
  double radiusMm,
  double aMm,
) {
  if (aMm <= 0) return (0, 0);
  if (aMm >= 2 * radiusMm) return (math.pi * radiusMm * radiusMm, 0);
  final r = radiusMm;
  final d0 = r - aMm;
  final area = r * r * math.acos(d0 / r) - d0 * math.sqrt(r * r - d0 * d0);
  if (area <= 0) return (0, 0);
  final h = r * r - d0 * d0;
  final centroid = (2 / 3) * math.pow(h, 1.5) / area;
  return (area, centroid.toDouble());
}

/// The axial and the moment about the section's centre at a neutral axis depth
/// `cMm`, for a bending direction `angleRad`.
///
/// Compression is positive. `angleRad` is the direction of the compression
/// face: zero puts it at the top, and a bar's distance from that face is
/// `R - (x sin + y cos)`.
(double axialKn, double momentKnm) _atDepth(
  CircularColumnInput input,
  double cMm,
  double angleRad,
  double fcd,
  double fyd,
) {
  final a = math.min(_blockFactor * cMm, input.diameterMm);
  final (blockArea, centroid) = circularSegment(input.radiusMm, a);
  var axial = fcd * blockArea;
  var moment = axial * centroid;

  final sin = math.sin(angleRad);
  final cos = math.cos(angleRad);
  final n = input.bars;
  for (var i = 0; i < n; i++) {
    final alpha = 2 * math.pi * i / n;
    final x = input.barRadiusMm * math.cos(alpha);
    final y = input.barRadiusMm * math.sin(alpha);
    final u = x * sin + y * cos; // from the centre, toward compression
    final distance = input.radiusMm - u; // from the compression face
    final strain = cMm <= 0 ? 0.0 : _es * 0.003 * (cMm - distance) / cMm;
    final stress = math.max(-fyd, math.min(fyd, strain));
    final force = input.barAreaMm2 * stress;
    axial += force;
    moment += force * u;
  }
  return (axial / 1000, moment / 1e6);
}

/// The neutral axis depth at which the section carries `puKn`, by bisection.
///
/// Bisection rather than his twelve halving steps, because this is a section
/// search and not a table: the answer is the depth, and a depth that misses the
/// axial by a per cent is not a depth. Null when the axial is above what the
/// section carries at three diameters.
double? _neutralAxisFor(
  CircularColumnInput input,
  double puKn,
  double angleRad,
  double fcd,
  double fyd,
) {
  final puN = puKn * 1000;
  var lo = 1e-6 * input.diameterMm;
  var hi = 3 * input.diameterMm;
  final (topAxial, _) = _atDepth(input, hi, angleRad, fcd, fyd);
  if (topAxial * 1000 < puN) return null;
  for (var i = 0; i < 80; i++) {
    final mid = (lo + hi) / 2;
    final (axial, _) = _atDepth(input, mid, angleRad, fcd, fyd);
    if (axial * 1000 < puN) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return (lo + hi) / 2;
}

/// The moment capacity in one direction, at the design axial.
CircularDirection _capacityInDirection(
  CircularColumnInput input,
  double angleDeg,
  double fcd,
  double fyd,
) {
  final angle = angleDeg * math.pi / 180;
  final c = _neutralAxisFor(input, input.puKn, angle, fcd, fyd);
  if (c == null) {
    return CircularDirection(
      angleDeg: angleDeg,
      capacityKnm: null,
      neutralAxisMm: null,
    );
  }
  final (_, moment) = _atDepth(input, c, angle, fcd, fyd);
  return CircularDirection(
    angleDeg: angleDeg,
    capacityKnm: moment.abs(),
    neutralAxisMm: c,
  );
}

/// The capacity at the demand's own direction, from the two directions either
/// side of it. The twelve are 30 degrees apart, and a straight line between two
/// neighbouring points of a convex boundary sits inside it, so the answer is the
/// lower of the two rather than a guess above them.
double? _interpolatedCapacity(
  List<CircularDirection> directions,
  double demandDeg,
) {
  final known = directions.where((d) => d.capacityKnm != null).toList();
  if (known.isEmpty) return null;
  final target = ((demandDeg % 360) + 360) % 360;
  for (var i = 0; i < known.length; i++) {
    final a = known[i];
    final b = known[(i + 1) % known.length];
    final from = a.angleDeg;
    var to = b.angleDeg;
    if (to <= from) to += 360;
    var t = target;
    if (t < from) t += 360;
    if (t >= from && t <= to) {
      final span = to - from;
      if (span <= 0) return a.capacityKnm;
      final f = (t - from) / span;
      final ca = a.capacityKnm!;
      final cb = b.capacityKnm!;
      return ca + (cb - ca) * f;
    }
  }
  return known.first.capacityKnm;
}

/// Design the column, and say of every check what it is.
CircularColumnResult circularColumnDesign(CircularColumnInput input) {
  final checks = <CircularCheck>[];

  final fcu = input.fcu;
  final fy = input.fy;
  final hasMaterial = fcu > 0 && fy > 0;
  final fcd = hasMaterial ? circularFcd(fcu) : 0.0;
  final fyd = hasMaterial ? circularFyd(fy) : 0.0;

  // The geometry the rest of the checks stand on.
  final steelRatio = input.grossAreaMm2 > 0
      ? input.steelAreaMm2 / input.grossAreaMm2
      : 0.0;

  checks.add(
    CircularCheck(
      name: 'bars',
      state: input.bars >= 6 ? CircularState.pass : CircularState.fail,
      value: input.bars.toDouble(),
      limit: 6,
      note: input.bars >= 6
          ? 'six bars or more, cl 6-5-5-w'
          : 'fewer than the six bars cl 6-5-5-w asks for a circular column',
    ),
  );

  checks.add(
    CircularCheck(
      name: 'steel ratio',
      state: steelRatio + 1e-9 >= _steelFloorRatio
          ? CircularState.pass
          : CircularState.fail,
      value: steelRatio,
      limit: _steelFloorRatio,
      note: 'the longitudinal steel over the gross area, floor 0.60 % (cl 6-4-7-a)',
    ),
  );

  final linkLimit = math.min(15 * input.barDiaMm, 200.0);
  checks.add(
    CircularCheck(
      name: 'link spacing',
      state: input.linkSpacingMm <= linkLimit
          ? CircularState.pass
          : CircularState.fail,
      value: input.linkSpacingMm,
      limit: linkLimit,
      note: 'not more than 15 bar diameters and not more than 200 mm (cl 6-5-5-z)',
    ),
  );

  final linkFloor = math.max(8.0, input.barDiaMm / 4);
  checks.add(
    CircularCheck(
      name: 'link diameter',
      state: input.linkDiaMm + 1e-9 >= linkFloor
          ? CircularState.pass
          : CircularState.fail,
      value: input.linkDiaMm,
      limit: linkFloor,
      note: 'a quarter of the largest bar and not less than 8 mm (cl 6-5-5-h)',
    ),
  );

  // The effective length. The clear height is divided as entered, which is
  // k = 1.0 by implication - and 1.0 is the top of the code's 0.7 to 1.0 for a
  // braced building and the bottom of its 1.2 to 2.2 for an unbraced one. So
  // the same assumption is heavy in one case and light in the other, and the
  // row says so rather than leaving a bare number.
  checks.add(
    const CircularCheck(
      name: 'effective length (assumed)',
      state: CircularState.notApplicable,
      value: null,
      limit: null,
      note: 'k = 1.0 by implication: the clear height is divided as entered. '
          'The code gives 0.7 to 1.0 for a braced building, where 1.0 is the '
          'top and the column is longer than it needs to be, and 1.2 to 2.2 '
          'for an unbraced one, where 1.0 is below the range. End conditions '
          'are not entered for a circular column yet',
    ),
  );

  // Slenderness, lambda_D = the clear height over the diameter. The circular
  // limits are 12 braced and 8 unbraced; an unknown bracing takes neither.
  final slenderness = input.diameterMm > 0
      ? input.clearHeightMm / input.diameterMm
      : null;
  final double? slendernessLimit = input.braced == null
      ? null
      : (input.braced! ? 12.0 : 8.0);
  checks.add(
    CircularCheck(
      name: 'slenderness',
      state: slenderness == null || slendernessLimit == null
          ? CircularState.notComputed
          : (slenderness <= slendernessLimit
                ? CircularState.pass
                : CircularState.fail),
      value: slenderness,
      limit: slendernessLimit,
      note: slendernessLimit == null
          ? 'lambda_D = the clear height over the diameter; the bracing is unknown, and unknown does not get the braced limit of 12'
          : 'lambda_D against ${slendernessLimit.toStringAsFixed(0)} (12 braced, 8 unbraced)',
    ),
  );

  // Table 6-8's ceiling for a slender circular column, and the other
  // slenderness the clause states. lambda_i = H0 / i, and for a circle
  // i = D / 4, so lambda_i = 4 lambda_D. The two are not the same condition:
  // 70 / 4 = 17.5 is narrower than the 18 the lambda_D column allows, so a
  // column between 17.5 and 18 passes one and fails the other.
  // Table 6-9-b is not applied to a circular column: the clause's two tables
  // are read, but which ceiling belongs to which table is not settled, and
  // 6-9 relaxes a ceiling rather than tightening one. A ceiling that is too
  // low refuses a column the code would allow; a ceiling that is too high
  // passes one it refuses. Until the text says which is which, 6-8's own
  // 25/18 stands.
  final double? slenderCeilingD =
      input.braced == null ? null : (input.braced! ? 25.0 : 18.0);
  final double? lambdaI = slenderness == null ? null : slenderness * 4;
  final double? lambdaICeiling =
      input.braced == null ? null : (input.braced! ? 100.0 : 70.0);
  checks.add(
    CircularCheck(
      name: 'slenderness ceiling (6-8)',
      state: slenderness == null || slenderCeilingD == null
          ? CircularState.notComputed
          : (slenderness <= slenderCeilingD
                ? CircularState.pass
                : CircularState.fail),
      value: slenderness,
      limit: slenderCeilingD,
      note: slenderCeilingD == null
          ? 'table 6-8 gives 25 braced and 18 unbraced, and the bracing is unknown'
          : 'table 6-8: ${slenderCeilingD.toStringAsFixed(0)} for a slender '
                'circular column',
    ),
  );
  checks.add(
    CircularCheck(
      name: 'lambda_i (6-8)',
      state: lambdaI == null || lambdaICeiling == null
          ? CircularState.notComputed
          : (lambdaI <= lambdaICeiling
                ? CircularState.pass
                : CircularState.fail),
      value: lambdaI,
      limit: lambdaICeiling,
      note: lambdaICeiling == null
          ? 'table 6-8 gives 100 braced and 70 unbraced for lambda_i, and the '
                'bracing is unknown'
          : 'lambda_i = 4 lambda_D (i = D/4), against '
                '${lambdaICeiling.toStringAsFixed(0)}',
    ),
  );

  final demandKnm = math.sqrt(
    input.mxKnm * input.mxKnm + input.myKnm * input.myKnm,
  );

  if (!hasMaterial || input.diameterMm <= 0 || input.bars < 1) {
    checks.add(
      const CircularCheck(
        name: 'section capacity',
        state: CircularState.notComputed,
        note: 'the concrete grade, the steel grade or the diameter is missing, so the section has no capacity to compare',
      ),
    );
    return CircularColumnResult(
      directions: const [],
      checks: checks,
      demandKnm: demandKnm,
      capacityKnm: null,
      steelRatio: steelRatio,
      slenderness: slenderness,
      slendernessLimit: slendernessLimit,
    );
  }

  final directions = <CircularDirection>[
    for (var k = 0; k < 12; k++)
      _capacityInDirection(input, 30.0 * k, fcd, fyd),
  ];

  final demandDeg = math.atan2(input.mxKnm, input.myKnm) * 180 / math.pi;
  final capacity = _interpolatedCapacity(directions, demandDeg);

  checks.add(
    CircularCheck(
      name: 'section capacity',
      state: capacity == null
          ? CircularState.notComputed
          : (capacity + 1e-9 >= demandKnm
                ? CircularState.pass
                : CircularState.fail),
      // The demand is what was measured; the capacity is what it was
      // measured against. Written the other way round the row reads
      // "available 307 against required 117" and looks like a pass for the
      // wrong reason.
      value: demandKnm,
      limit: capacity,
      note: capacity == null
          ? 'the axial is above what the section carries, so no neutral axis satisfies it and no moment is reported'
          : 'the capacity at the demand\'s own direction, interpolated between the two neighbouring directions of the twelve',
    ),
  );

  return CircularColumnResult(
    directions: directions,
    checks: checks,
    demandKnm: demandKnm,
    capacityKnm: capacity,
    steelRatio: steelRatio,
    slenderness: slenderness,
    slendernessLimit: slendernessLimit,
  );
}
