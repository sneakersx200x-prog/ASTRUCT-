// The doubly reinforced rectangular section, cl 4-2-1-2-4-د, printed p.4-8
// (PDF 88), with the five conditions printed on p.4-9 (PDF 89) of the 445-page
// ECP 203-2025 copy (`ECP203-2025-compressed-6f2d5588.pdf`; printed page =
// PDF page - 80 in chapter 4, the offset recorded in `docs/code-map.md`). Both
// pages were opened and read on 2026-12-27, not taken from a record: the heading
// prints «٤-٢-١-٢-٤-د- القطاعات المستطيلة المعرضة لعزوم انحناء ذات تسليح في
// الشد وفي الضغط».
//
// The clause as p.4-8 prints it: under «٤-٢-١-٢ القطاعات المعرضة لعزوم انحناء»
// the lettered sub-clauses run أ to ح over pp.4-4 to 4-10. 4-2-1-2-1 (Eq [4-1])
// is the singly reinforced section; the fourth letter is this one, and it prints
//
//   Mu = Rmax (f_cu/γ_c) b d² + (f_y/γ_s) A's (d − d')  ≥ Mu(applied)  [4-6]
//   A_s (f_y/γ_s) = 0.67 a_max b f_cu/γ_c + A's f_y/γ_s                 [4-7]
//
// where Mu(applied) is «أقصى العزم المؤثر على القطاع والمحسوب وفقا لحالات
// التحميل القصوى المعطاة في الباب الثالث».
//
// The limit is the app's own kKlim (input/tools/k_limits.dart), the same one the
// section search and the slab and footing engines use: one limit, one rule. The
// block depth at that limit is a_max = 0.8 (c/d)_lim d, which is
// d (1 − sqrt(1 − 2 kKlim)) - NOT kKlim d, which is 12 per cent shallower at
// f_y 420.
//
// The five conditions of p.4-9, as the page prints them: (1) the compression
// steel's strain times E_s shall be at least f_y/γ_s, waived under d'/d of 0.20
// (mild 240), 0.15 (350) and 0.10 (400 and 420); (2) the bars are not further
// apart than 15 diameters of the compressed bar, so they cannot buckle; (3) the
// conditions of forming and deflection; (4) «يُفضّل» A's is not above 4 per cent
// of As - a preference, and it says so; (5) «في جميع الأحوال» there is
// compression steel of at least 10 per cent of the tension steel in beams,
// because it limits long-term deflection. The floor governs the steel; the
// preference is reported and moves nothing.
import '../../input/tools/k_limits.dart';
import '../slab/slab_engine.dart' show flexureAs, sqrtOf;

/// Whether a beam past the singly reinforced limit is designed with compression
/// steel (cl 4-2-1-2-4-د) or refused. It was false while the clause's method was
/// not implemented. The method is now in [designDoublyReinforced], so it is
/// true. The switch stays because the refusal is still the honest answer where
/// the clause's equations do not reach: they are written for a rectangle, and a
/// flanged section past its limit keeps the refusal.
const bool kDoublyReinforcedSection = true;

/// p.4-9 item 5, «في جميع الأحوال»: the compression steel provided is at least
/// this fraction of the tension steel.
const double kCompressionSteelFloorFraction = 0.10;

/// p.4-9 item 4: the page *prefers* the compression steel not above this
/// fraction of the tension steel. A preference, not a limit, and it never moves
/// a number.
const double kCompressionSteelPreferredFraction = 0.04;

/// p.4-9 item 2: the stirrups over the compression bars are not further apart
/// than 15 diameters of the compressed bar.
const double kCompressionTieBarFactor = 15;

/// The d'/d under which p.4-9 item 1 waives the strain check, by grade: 0.20
/// for mild steel, 0.15 up to 350, 0.10 up to 420. Above 420 the item prints no
/// waiver, so the strain is always checked and the answer is null.
double? compressionSteelWaiverOverD(double fy) {
  if (fy <= 240) return 0.20;
  if (fy <= 350) return 0.15;
  if (fy <= 420) return 0.10;
  return null;
}

/// The doubly reinforced design of cl 4-2-1-2-4-د: the steel Eq [4-7] asks for
/// on both faces, and what the five conditions of p.4-9 say about it.
class DoublyReinforcedResult {
  const DoublyReinforcedResult({
    required this.muKnm,
    required this.doublyReinforced,
    required this.muMax,
    required this.aMax,
    required this.xMax,
    required this.dPrime,
    required this.asConcrete,
    required this.asPrime,
    required this.as,
    required this.fsPrime,
    required this.leverArm,
    required this.asPrimeOverAs,
    required this.asPrimeFloor,
    required this.asPrimeFloorMet,
    required this.strainCheckRequired,
    required this.strainOk,
    required this.asPrimeAbovePreferred,
    required this.asPrimeBelowFloor,
    required this.ok,
    required this.notes,
  });

  /// The moment designed for, kN.m.
  final double muKnm;

  /// Whether the moment was past the singly reinforced limit, so the clause's
  /// compression steel is what carries the excess. False is the singly
  /// reinforced answer, returned unchanged.
  final bool doublyReinforced;

  /// Eq [4-6] first term: kKlim f_cd b d², kN.m.
  final double muMax;

  /// a_max, the block depth at the limit, mm. Eq [4-7] uses it as 0.67 a_max b.
  final double aMax;

  /// x_max = a_max / 0.8, the neutral axis depth the strain check is taken at.
  final double xMax;

  /// d', the depth of the compression steel from the compression face, mm.
  final double dPrime;

  /// The concrete's share of the tension steel, Eq [4-7] first term, mm2.
  final double asConcrete;

  /// A's, the compression steel, mm2: Eq [4-6]'s second term solved, raised to
  /// item 5's floor when the equation asks for less.
  final double asPrime;

  /// As, the total tension steel, Eq [4-7], mm2.
  final double as;

  /// f_s' = ε_s' E_s at x_max, N/mm2, not capped at f_y/γ_s: the check is
  /// whether the strain delivers f_y/γ_s, so the number reported is what the
  /// strain delivers.
  final double fsPrime;

  /// d − a_max/2, the lever arm of the concrete's share, mm.
  final double leverArm;

  /// A's / As, as a fraction.
  final double asPrimeOverAs;

  /// Item 5's floor: 10 per cent of As, mm2.
  final double asPrimeFloor;

  /// Whether the compression steel the equation asks for reaches item 5's
  /// floor. False means the floor governs what is drawn, not the strength.
  final bool asPrimeFloorMet;

  /// Whether item 1's strain check has to be made: it is waived under the
  /// d'/d the item prints for the grade, and required otherwise.
  final bool strainCheckRequired;

  /// Whether f_s' reaches f_y/γ_s.
  final bool strainOk;

  /// Item 4: A's above 4 per cent of As. A preference, not a limit.
  final bool asPrimeAbovePreferred;

  /// Item 5: the equation asked for less than 10 per cent of As, so the floor
  /// set the compression steel.
  final bool asPrimeBelowFloor;

  /// The clause's conditions hold, so the steel above develops the moment.
  final bool ok;

  /// What each condition did, one line each, with its clause and page.
  final List<String> notes;

  String get note => notes.join(' | ');
}

/// Whether a moment takes the concrete block past a_max at this face, on the
/// section's own width and depth.
bool pastSinglyLimit({
  required double muKnm,
  required double d,
  required double b,
  required double fcu,
  required double fy,
}) {
  if (muKnm <= 0 || d <= 0 || b <= 0) return false;
  final fcd = 0.67 * fcu / 1.5;
  final disc = d * d - 2 * muKnm * 1e6 / (fcd * b);
  if (disc <= 0) return true;
  return d - sqrtOf(disc) > 0.8 * rMaxRowFor(fy).cmaxOverD * d + 1e-9;
}

/// The doubly reinforced section of cl 4-2-1-2-4-د, printed p.4-8, for a
/// rectangular section. [d] is the effective depth to the tension steel and
/// [dPrime] the depth of the compression steel from the compression face, so the
/// caller passes the face it is designing: d = dB with d' from the top for a
/// sagging moment, d = dT with d' from the bottom for a hogging one.
DoublyReinforcedResult designDoublyReinforced({
  required double width,
  required double d,
  required double dPrime,
  required double fcu,
  required double fy,
  required double muKnm,
  double gammaC = 1.5,
  double gammaS = 1.15,
  bool redistribution = true,
  double compressionBarDiameter = 0,
  double stirrupSpacing = 0,
}) {
  final fcd = 0.67 * fcu / gammaC;
  final fyd = fy / gammaS;
  final row = rMaxRowFor(fy, redistribution: redistribution);
  final k = kKlimFor(fy, redistribution: redistribution);
  final aMax = 0.8 * row.cmaxOverD * d;
  final xMax = aMax / 0.8;
  final muMax = k * fcd * width * d * d / 1e6;
  final notes = <String>[];

  // Item 1's waiver, as printed on p.4-9. Above 420 the item prints none, and
  // then the strain is always checked.
  final double? waiver = compressionSteelWaiverOverD(fy);
  final double dPrimeOverD = d <= 0 ? 0 : dPrime / d;
  final bool strainCheckRequired =
      waiver == null || dPrimeOverD >= waiver - 1e-12;
  final double strain = xMax <= 0 ? 0 : 0.003 * (xMax - dPrime) / xMax;
  final double fsPrime = strain * 200000;

  // Under the limit the section is the singly reinforced one and this clause
  // does not apply: the block is solved for the moment asked for, and A's is
  // zero. Returning the block at a_max here would have sized every light beam
  // for the limit moment.
  if (muKnm <= muMax + 1e-9) {
    final disc = d * d - 2 * muKnm * 1e6 / (fcd * width);
    final a = disc <= 0 ? aMax : d - sqrtOf(disc);
    final asSingly = disc <= 0
        ? fcd * width * aMax / fyd
        : flexureAs(muKnm, d, fcd, fyd, b: width);
    return DoublyReinforcedResult(
      muKnm: muKnm,
      doublyReinforced: false,
      muMax: muMax,
      aMax: a,
      xMax: a / 0.8,
      dPrime: dPrime,
      asConcrete: asSingly,
      asPrime: 0,
      as: asSingly,
      fsPrime: 0,
      leverArm: d - a / 2,
      asPrimeOverAs: 0,
      asPrimeFloor: 0,
      asPrimeFloorMet: true,
      strainCheckRequired: false,
      strainOk: true,
      asPrimeAbovePreferred: false,
      asPrimeBelowFloor: false,
      ok: true,
      notes: [
        'p.4-8: the moment ${muKnm.toStringAsFixed(2)} kN.m is under the singly '
            'reinforced limit ${muMax.toStringAsFixed(2)} kN.m, so the section '
            'is the singly reinforced one \u2066(Eq [4-2])\u2069 and cl 4-2-1-2-د is not '
            'used',
      ],
    );
  }

  // Eq [4-6] solved for A's, then Eq [4-7] for As.
  final double denom = d - dPrime;
  final double asPrimeEq = denom <= 0
      ? double.infinity
      : (muKnm - muMax) * 1e6 / (fyd * denom);
  final double asConcrete = fcd * width * aMax / fyd;
  double asPrime = asPrimeEq < 0 ? 0 : asPrimeEq;
  double as = asConcrete + asPrime;

  // Item 5, p.4-9, «في جميع الأحوال»: the compression steel provided is at
  // least 10 per cent of the tension steel. It is a detailing floor on what is
  // drawn, not a term in the strength equation: Eq [4-6] decides the strength,
  // and this says what has to be there whatever the strength asked for. The two
  // numbers are reported side by side rather than one overwriting the other,
  // because a floor folded into the equation stops being visible and stops
  // being a separate requirement.
  final double asPrimeFloor = kCompressionSteelFloorFraction * as;
  final bool belowFloor = asPrime < asPrimeFloor - 1e-9;

  // Item 4, p.4-9: the print prefers A's not above 4 per cent of As.
  final double asPrimeOverAs = as <= 0 ? 0 : asPrime / as;
  final bool abovePreferred =
      asPrimeOverAs > kCompressionSteelPreferredFraction + 1e-9;

  final bool strainOk = fsPrime >= fyd - 1e-9;
  final bool ok = (!strainCheckRequired || strainOk) && denom > 0;
  final double leverArm = d - aMax / 2;

  notes.add(
    'p.4-8 [4-6], doubly reinforced \u2066(cl 4-2-1-2-د)\u2069: Mu,max = kKlim f_cd b d² = '
    '${muMax.toStringAsFixed(2)} kN.m, carried on a_max '
    '${aMax.toStringAsFixed(1)} mm (c/d ${row.cmaxOverD.toStringAsFixed(2)}, '
    'kKlim ${k.toStringAsFixed(6)}'
    '${redistribution ? ', Table 4-2 p.4-7 with redistribution' : ', Table 4-1 p.4-6'})',
  );
  notes.add(
    'p.4-8 [4-7]: As = ${asConcrete.toStringAsFixed(1)} mm2 in the concrete '
    '(0.67 a_max b f_cu/γ_c) + A\'s ${asPrime.toStringAsFixed(1)} mm2 = '
    '${as.toStringAsFixed(1)} mm2; lever arm d − a_max/2 = '
    '${leverArm.toStringAsFixed(1)} mm',
  );
  notes.add(
    strainCheckRequired
        ? '${strainOk ? '' : 'FAIL | '}p.4-9 item 1: d\'/d '
              '${dPrimeOverD.toStringAsFixed(3)} is not under the '
              '${waiver?.toStringAsFixed(2) ?? 'printed'} waiver for f_y '
              '${fy.toStringAsFixed(0)}, so the strain is checked at x_max '
              '${xMax.toStringAsFixed(1)} mm: strain '
              '${strain.toStringAsFixed(5)}, f_s\' '
              '${fsPrime.toStringAsFixed(1)} N/mm2 against f_y/γ_s '
              '${fyd.toStringAsFixed(1)}, which '
              '${strainOk ? 'holds' : 'fails: the compression steel does not reach f_y/γ_s at the limit, so the moment Eq [4-6] assumes is not developed'}'
        : 'p.4-9 item 1 waived: d\'/d ${dPrimeOverD.toStringAsFixed(3)} is '
              'under ${waiver.toStringAsFixed(2)} for f_y '
              '${fy.toStringAsFixed(0)}, so the compression steel is taken to '
              'yield',
  );
  if (compressionBarDiameter > 0) {
    final sItem2 = kCompressionTieBarFactor * compressionBarDiameter;
    notes.add(
      stirrupSpacing > 0
          ? '${stirrupSpacing <= sItem2 + 1e-9 ? '' : 'FAIL | '}p.4-9 item 2: '
                '15 d_b of the compression bar = ${sItem2.toStringAsFixed(0)} mm '
                'against the spacing ${stirrupSpacing.toStringAsFixed(0)} mm'
          : 'p.4-9 item 2: 15 d_b of the compression bar = '
                '${sItem2.toStringAsFixed(0)} mm; the spacing was not given, so '
                'it is not compared',
    );
  } else {
    notes.add(
      'p.4-9 item 2: the compression bar diameter was not given, so the 15 d_b '
      'limit is not computed',
    );
  }
  notes.add(
    'p.4-9 item 3: the forming and buckling of the compression bars is a '
    'detail this engine does not evaluate, and a check that did not run is not '
    'a pass',
  );
  if (abovePreferred) {
    notes.add(
      'p.4-9 item 4 (preference, not a limit): the compression steel added to '
      'resist the moment is ${asPrime.toStringAsFixed(1)} mm2, '
      '${(asPrimeOverAs * 100).toStringAsFixed(1)} per cent of As, above the 4 '
      'per cent the page prefers. What the item prefers is a section that does '
      'not lean on compression steel for strength: enlarge the section rather '
      'than add more top steel. The design stands as computed',
    );
  }
  notes.add(
    belowFloor
        ? 'p.4-9 item 5: the compression steel provided is at least 10 per cent '
              'of the tension steel = ${asPrimeFloor.toStringAsFixed(1)} mm2, '
              'and Eq [4-6] asks for ${asPrime.toStringAsFixed(1)} mm2 '
              '(${(asPrimeOverAs * 100).toStringAsFixed(1)} per cent), so the '
              'floor governs what is drawn and the strength is unchanged'
        : 'p.4-9 item 5: the compression steel provided is at least 10 per cent '
              'of the tension steel = ${asPrimeFloor.toStringAsFixed(1)} mm2; '
              'Eq [4-6] asks for ${asPrime.toStringAsFixed(1)} mm2 and governs',
  );

  return DoublyReinforcedResult(
    muKnm: muKnm,
    doublyReinforced: asPrime > 0,
    muMax: muMax,
    aMax: aMax,
    xMax: xMax,
    dPrime: dPrime,
    asConcrete: asConcrete,
    asPrime: asPrime,
    as: as,
    fsPrime: fsPrime,
    leverArm: leverArm,
    asPrimeOverAs: asPrimeOverAs,
    asPrimeFloor: asPrimeFloor,
    asPrimeFloorMet: !belowFloor,
    strainCheckRequired: strainCheckRequired,
    strainOk: strainOk,
    asPrimeAbovePreferred: abovePreferred,
    asPrimeBelowFloor: belowFloor,
    ok: ok,
    notes: notes,
  );
}

/// The steel a section can hold and still be built: 4 per cent of the gross
/// section, on the sum of both faces. Not a strength check - a bar-fit check.
/// Past it the answer is a bigger section, not more steel.
const double kBeamSteelCeilingFraction = 0.04;

double beamSteelCeilingMm2({required double widthMm, required double depthMm}) =>
    kBeamSteelCeilingFraction * widthMm * depthMm;

/// Kept for the reader who wants the root: the block depth at the singly
/// reinforced limit, from the table's own c/d.
double blockDepthAtLimitMm(double d, double fy) =>
    0.8 * rMaxRowFor(fy).cmaxOverD * d;
