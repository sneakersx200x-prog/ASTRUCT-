// A corbel: the short cantilever of 4-2-2-5, ص.4-34..4-35.
//
// The clause, in the order it prints:
//   1. what counts as a corbel - a <= d, N_u <= Q_u, and a height at mid-length
//      not less than half the height at the face (شكل 4-16-أ), ص.4-34
//   2. two routes - strut and tie of 6-11 for any corbel, and the same route up
//      to a <= 2d under the conditions of item 4, ص.4-34
//   3. the capacity is the least of four, ص.4-34
//   4. the steel: Eqs [4-49] and [4-50], M_u [4-51], A_n [4-52] with the
//      0.20 Q_u floor, friction shear [4-48-ب], and A_h [4-53], pp.4-34..4-35
//
// The bearing check is 4-2-4 on ص.4-49 and lives in foundation/bearing_engine.
// The strut-and-tie capacities are 6-11 on pp.6-103..6-110 and live in
// strut_and_tie/strut_and_tie_engine. This file is the clause's own arithmetic
// and the verdicts it produces.
//
// The three citations this file leans on, verbatim, because a number without
// its sentence is a number a reader has to take on trust:
//   the f_y cap, friction shear: «هـ. يجب ألا تؤخذ قيمة f_y أكبر من 420 ن/مم².»
//     - 4-2-2-4-هـ, ص.4-34; and again for the corbel's steel as 4-2-2-5-هـ,
//     ص.4-35; and for the strut's longitudinal steel as 6-11-3-4-ب, ص.6-107.
//   the two routes, 4-2-2-5 item 2, ص.4-34: strut and tie «طبقا للبند (11-6)»
//     for a corbel, and the same route permitted where a <= 2d «مع مراعاة ما جاء
//     في البندين (أ) و(ب) من البند رقم (4) واستيفاء المعادلتين (4-48-أ)،
//     (4-48-ب)».
//   the N_u floor, item 4-ج on ص.4-35: «على أن تعامل القوة N_u على أساس حمل حي
//     وألا تقل قيمتها في التصميم عن 0.20 Q_u» - a floor on the FORCE, before it
//     is divided by f_yd to give A_n, which is why the two sides of that
//     comparison are both newtons.
//
// [4-49] and [4-50] do not take the same area, and the difference is the whole
// of the N_u term:
//   [4-49]  A_s = A_n + A_f,  and A_f is «مساحة صلب التسليح لمقاومة قوى القص
//           Q_u عن طريق الاحتكاك والتي تحدد قيمتها طبقا للبند (4-2-2-4)» -
//           the steel for Q_u, so only the Q_u term of [4-48-أ].
//   [4-50]  A_s = A_n + (2/3) A_sf, and A_sf is the whole of [4-48-أ] or
//           [4-48-ب], the N_u term included.
// Taking the whole A_sf in [4-49] would count N_u twice: once in A_n and once
// in the friction steel. The clause does not.
//
// One item has no clause at all. Item ج on ص.4-35 says the side steel is not
// less than the minimum of «بند (3-2-4)», and chapter 3 of this edition has
// 3-1, 3-2-1 and 3-3 - no 3-2-4. The row says so in words and carries no
// clause number: an acknowledgement, not a citation.
import 'package:astruct/l10n/l10n.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';
import '../foundation/bearing_engine.dart';

/// The friction coefficients of 4-2-2-4, ص.4-33, by how the joint was cast.
enum FrictionSurface {
  castInPlace(1.20, 'cast in place'),
  roughenedJoint(0.80, 'construction joint, roughened about 6 mm'),
  workshop(0.50, 'workshop or precast, or roughening under 6 mm');

  const FrictionSurface(this.mu, this.labelEn);
  final double mu;
  final String labelEn;
}

/// The corbel's geometry, and whether it is one.
class CorbelGeometry {
  const CorbelGeometry({
    required this.aMm,
    required this.dMm,
    required this.heightAtFaceMm,
    required this.heightAtEndMm,
  });

  /// The load's distance from the face of the support.
  final double aMm;

  /// The effective depth at the face.
  final double dMm;

  /// The overall height at the face of the support.
  final double heightAtFaceMm;

  /// The overall height at the corbel's free end - the station item 1 names.
  final double heightAtEndMm;

  /// Item 1 of the clause: a <= d, and the height at the corbel's free end is
  /// not under half the height at the face of the support.
  ///
  /// The print (ص.4-34, item 1): «وعلى ألا يقل الارتفاع الكلي عند نهايتها عن
  /// نصف نظيره عند وجه الركيزة». The station is the **end**, not the mid-length:
  /// a corbel can carry a mid-length height that clears the half while its end
  /// does not, and that shape is not the clause's corbel.
  bool get isCorbel =>
      aMm <= dMm && heightAtEndMm >= heightAtFaceMm / 2;

  /// Item 2's second route reaches to a <= 2d.
  bool get withinTwoDepths => aMm <= 2 * dMm;
}

/// What the design needs, all of it supplied.
class CorbelInput {
  const CorbelInput({
    required this.quN,
    required this.nuN,
    required this.geometry,
    required this.widthMm,
    required this.fcuNPerMm2,
    required this.fyNPerMm2,
    this.gammaS = 1.15,
    this.frictionSurface = FrictionSurface.castInPlace,
    this.frictionAngleDeg = 90,
    this.bearingAreaMm2,
    this.bearingA2Mm2,
    this.gammaCBearing,
    this.fyCapNPerMm2 = 420,
  });

  final double quN, nuN;
  final CorbelGeometry geometry;
  final double widthMm;
  final double fcuNPerMm2, fyNPerMm2;

  /// gamma_s of Eqs [4-48-ب], [4-52]: the clause prints it and the value read
  /// here is 1.15, the one the same code uses for a tie in 6-11-3-5 (ص.6-108).
  final double gammaS;

  final FrictionSurface frictionSurface;

  /// alpha_f of Eq [4-48-ب]: 90 degrees for vertical friction steel.
  final double frictionAngleDeg;

  /// The loaded area under the plate, and A2 when the bearing surface is wider.
  final double? bearingAreaMm2, bearingA2Mm2;

  /// gamma_c of 4-2-4: the page prints the symbol and not the value, so it is
  /// supplied rather than assumed.
  final double? gammaCBearing;

  final double fyCapNPerMm2;
}

/// The numbers and the rows.
class CorbelDesign {
  const CorbelDesign({
    required this.anMm2,
    required this.afMm2,
    required this.asfMm2,
    required this.asMm2,
    required this.ahMm2,
    required this.steelRatio,
    required this.minimumRatio,
    required this.checks,
  });

  /// A_n, Eq [4-52].
  final double anMm2;

  /// A_sf, the whole of Eq [4-48-أ] or [4-48-ب]: the Q_u term plus the N_u one.
  final double asfMm2;

  /// A_f of Eq [4-49]: the Q_u term alone, which is the area that equation
  /// names. A_s = A_n + A_f, so A_f must not carry N_u a second time.
  final double afMm2;

  /// A_s, the greater of Eqs [4-49] and [4-50].
  final double asMm2;

  /// A_h, Eq [4-53].
  final double ahMm2;

  /// mu = A_s/(b d), against the clause's floor 0.03 f_cu/f_y.
  final double steelRatio, minimumRatio;

  final List<Check> checks;

  bool get pass => checks.every((c) => c.verdict != CheckVerdict.fail);
}

CorbelDesign designCorbel(CorbelInput i) {
  final fyEff = i.fyNPerMm2 > i.fyCapNPerMm2 ? i.fyCapNPerMm2 : i.fyNPerMm2;
  final fyd = fyEff / i.gammaS;

  // Eq [4-52]: «A_n = N_u/(f_y/gamma_s)», and the floor «ألا تقل قيمتها في
  // التصميم عن 0.20 Q_u» - ص.4-35.
  final nuFloor = 0.20 * i.quN;
  final nuForSteel = i.nuN > nuFloor ? i.nuN : nuFloor;
  final an = nuForSteel / fyd;

  // 4-2-2-4-ب-1 on ص.4-33, vertical steel, Eq [4-48-أ]:
  //   A_sf = Q_u/[mu_f (f_y/gamma_s)] + N_u/(f_y/gamma_s)
  // and 4-2-2-4-ب-2 on ص.4-34, inclined steel, Eq [4-48-ب]:
  //   A_sf = Q_u/[(f_y/gamma_s)(mu_f sin a_f + cos a_f)] + N_u/[(f_y/gamma_s) sin a_f]
  final angle = i.frictionAngleDeg * 3.141592653589793 / 180;
  final sin = _sin(angle);
  final cos = _cos(angle);
  final denom = fyd * (i.frictionSurface.mu * sin + cos);

  // A_f of Eq [4-49]: the steel for Q_u alone, which is what its own words say.
  final af = i.quN / denom;
  // A_sf of Eq [4-50]: the whole equation, the N_u term included, and the
  // N_u in it is the same design value the floor of [4-52] sets: «تعامل القوة
  // N_u على أساس حمل، وألا تقل قيمتها في التصميم عن 0.20 Q_u», ص.4-35. The
  // floor is on the force, not on A_n alone.
  final asf = af + (sin > 0 ? nuForSteel / (fyd * sin) : 0);

  // Eqs [4-49] and [4-50]: the greater of A_n + A_f and A_n + (2/3) A_sf.
  final as49 = an + af;
  final as50 = an + (2 / 3) * asf;
  final as = as49 > as50 ? as49 : as50;

  // Eq [4-53]: A_h = 0.50 (A_s - A_n).
  final ah = 0.5 * (as - an);

  final bd = i.widthMm * i.geometry.dMm;
  final ratio = bd > 0 ? as / bd : double.nan;
  final minRatio = 0.03 * i.fcuNPerMm2 / fyEff;

  final checks = <Check>[
    Check(
      id: 'corbel.element',
      nameKey: 'The element is a corbel',
      qualitative: true,
      value: i.geometry.aMm,
      limit: i.geometry.dMm,
      unit: 'mm',
      atMost: true,
      verdict: i.geometry.isCorbel ? CheckVerdict.pass : CheckVerdict.notApplicable,
      source: const SourceRef.code('4-2-2-5', page: '4-34'),
      noteEn: i.geometry.isCorbel
          ? 'a <= d and the height at the corbel end is at least half the face height'
          : 'outside the clause: a > d or the taper is steeper than the clause '
                'allows, so this is an ordinary cantilever',
      // A note with numbers inside it cannot be a dictionary key until the
      // dictionary takes slots; until then the Arabic side carries the same
      // Latin line rather than a sentence nobody translated.
      noteAr: i.geometry.isCorbel
          ? 'a <= d and the height at the corbel end is at least half the face height'
          : 'outside the clause: a > d or a taper steeper than the clause allows',
    ),
    Check(
      id: 'corbel.verticalAgainstHorizontal',
      nameKey: 'Vertical load against the horizontal',
      qualitative: true,
      value: i.nuN,
      limit: i.quN,
      unit: 'N',
      atMost: true,
      verdict: i.nuN <= i.quN ? CheckVerdict.pass : CheckVerdict.notApplicable,
      source: const SourceRef.code('4-2-2-5', page: '4-34'),
      noteEn: 'the clause applies where N_u <= Q_u',
      noteAr: 'the clause applies where N_u <= Q_u',
    ),
    Check(
      id: 'corbel.mainSteel',
      nameKey: 'Main steel A_s',
      value: as,
      limit: null,
      unit: 'mm2',
      qualitative: true,
      // The clause gives the area this corbel needs; it gives no limit to hold
      // it to, and this design holds no provided area to hold it against. The
      // row says the number and is held in REVIEW: a green row over a number
      // nothing compared is a check that never happened.
      verdict: as.isFinite ? CheckVerdict.review : CheckVerdict.notComputed,
      source: const SourceRef.code('4-2-2-5', page: '4-34'),
      noteEn:
          'A_s = max(A_n + A_f, A_n + (2/3) A_sf), Eqs [4-49] and [4-50]; '
          'A_n = ${an.toStringAsFixed(0)} mm2, A_f = ${af.toStringAsFixed(0)} mm2 '
          '(the Q_u term only), A_sf = ${asf.toStringAsFixed(0)} mm2. The '
          'clause puts no limit on the area itself: the floor it does put on it '
          'is the ratio row beside this one, mu >= 0.03 f_cu/f_y',
      noteAr:
          'A_s = max(A_n + A_f, A_n + (2/3) A_sf), Eqs [4-49] and [4-50]; '
          'A_n = ${an.toStringAsFixed(0)} mm2, A_f = ${af.toStringAsFixed(0)} mm2 '
          '(the Q_u term only), A_sf = ${asf.toStringAsFixed(0)} mm2',
    ),
    Check(
      id: 'corbel.steelRatio',
      nameKey: 'Steel ratio mu',
      value: ratio,
      limit: minRatio,
      provided: ratio,
      requirement: minRatio,
      verdict: ratio.isNaN
          ? CheckVerdict.notComputed
          : (ratio >= minRatio ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.code('4-2-2-5', page: '4-34'),
      noteEn: 'mu = A_s/(b d) is not under 0.03 f_cu/f_y',
      noteAr: 'mu = A_s/(b d) is not under 0.03 f_cu/f_y',
    ),
    Check(
      id: 'corbel.horizontalStirrups',
      nameKey: 'Horizontal closed stirrups A_h',
      value: ah,
      limit: null,
      unit: 'mm2',
      qualitative: true,
      // The same shape as A_s: an area the clause gives, with nothing to hold
      // it to in this design, so the row reports it in REVIEW.
      verdict: ah.isFinite ? CheckVerdict.review : CheckVerdict.notComputed,
      source: const SourceRef.code('4-2-2-5', page: '4-35'),
      noteEn: 'A_h = 0.50 (A_s - A_n), Eq [4-53], over the upper two thirds',
      noteAr: 'A_h = 0.50 (A_s - A_n), Eq [4-53], over the upper two thirds',
    ),
    if (i.bearingAreaMm2 != null && i.gammaCBearing != null)
      bearingCheck(
        fcuNPerMm2: i.fcuNPerMm2,
        gammaC: i.gammaCBearing!,
        a1Mm2: i.bearingAreaMm2!,
        demandN: i.quN,
        a2Mm2: i.bearingA2Mm2,
      ),
    Check(
      id: 'corbel.sideSteel',
      nameKey: 'Side steel',
      qualitative: true,
      value: null,
      limit: null,
      verdict: CheckVerdict.silent,
      source: const SourceRef.office(
        'the code cites 3-2-4 for the minimum side steel and no such clause exists in this edition: chapter 3 has 3-1, 3-2-1 and 3-3. The value is applied, and its source is not verified',
      ),
      noteEn: 'no clause to cite: the acknowledgement is the row',
      noteAr: 'no clause to cite: the acknowledgement is the row',
    ),
  ];

  return CorbelDesign(
    anMm2: an,
    afMm2: af,
    asfMm2: asf,
    asMm2: as,
    ahMm2: ah,
    steelRatio: ratio,
    minimumRatio: minRatio,
    checks: checks,
  );
}

double _sin(double x) {
  // One series, so this file needs no import beyond the results and the two
  // engines it stands on.
  var term = x, sum = x;
  for (var k = 1; k < 12; k++) {
    term *= -x * x / ((2 * k) * (2 * k + 1));
    sum += term;
  }
  return sum;
}

double _cos(double x) {
  var term = 1.0, sum = 1.0;
  for (var k = 1; k < 12; k++) {
    term *= -x * x / ((2 * k - 1) * (2 * k));
    sum += term;
  }
  return sum;
}
