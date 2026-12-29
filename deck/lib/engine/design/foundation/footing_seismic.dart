// The two equilibrium checks of the seismic chapter, at the footing.
//
// 8-8-2-4 on printed p.151 of ECP 201 (2012 print, PDF 176) says the building
// must be in equilibrium under the 8-5 load combinations, "especially for
// overturning and sliding". It prints no numerical factor: the factors are the
// engineer's, and they are inputs here for that reason - a number the code does
// not print must not appear on a sheet as if it did.
//
// The footing is where that load arrives. A footing designed on the gravity
// axial alone is designed without the earthquake that reaches it, and the whole
// chain - base shear, frames in the direction, columns in the frame - has to be
// stated before there is a horizontal load to check against. Every one of those
// numbers is nullable, and a missing one is NOT COMPUTED and never a pass.
import '../../../l10n/l10n.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';

/// The clause these two checks come from, as the print numbers it.
const SourceRef kEquilibriumSource =
    SourceRef.code201('8-8-2-4', page: 'p.151');

/// The footing's own equilibrium, from numbers that are stated or absent.
class FootingEquilibrium {
  const FootingEquilibrium({
    required this.sliding,
    required this.overturning,
    required this.kern,
    this.outsideKern,
    this.eccentricityRatio,
    required this.horizontalKN,
    required this.axialKN,
    required this.momentKNm,
    this.lateralCaseName,
    this.padWeightKN,
    this.soilWeightKN,
  });

  final Check sliding;
  final Check overturning;

  /// The resultant against the kern, under this lateral case.
  ///
  /// The kern measured here is the LATERAL case's own: e/B across the one
  /// direction the case pushes, past 1/6 the base lifts off the soil. It is
  /// not the gravity path's kern and it does not stand in for it:
  /// [footing_engine.dart] measures 6|ex|/B + 6|ey|/L on the gravity moments
  /// only (footing_engine.dart:1461), and the overturning moment of the lateral
  /// case never enters ex/ey - the two combinations it sizes on both carry
  /// f.mxKNm/f.myKNm (footing_engine.dart:1037). Neither check covers the
  /// other: a footing can be inside this kern and refused by that one, and the
  /// reverse. A reader who takes one for full coverage has read the wrong one.
  ///
  /// REVIEW and not FAIL: 6-7-2-1, p.6-69, gives the linear distribution over
  /// the whole base, and the 2025 print carries no rule for the lifted case.
  /// The app does not invent a seismic allowance for it, so the row says the
  /// resultant is outside the kern, that the print is silent, and that no
  /// pressure is computed - and the engineer decides. FAIL would be a verdict
  /// the code does not give.
  final Check kern;

  /// True when e/B passes 1/6 under this case, false when it does not, null
  /// when e or the footing size is not held. A boolean and not a zero: a
  /// footing nobody measured is not a footing inside the kern.
  final bool? outsideKern;

  /// e/B under this case, the number the two states above are read from.
  final double? eccentricityRatio;

  /// The numbers the two checks used, kept so the sheet can print the division
  /// and not only its answer.
  final double? horizontalKN;
  final double? axialKN;
  final double? momentKNm;

  /// The case the horizontal load and the moment came from, by name, so a row
  /// can say which case governed. A sliding check is a check of one case, and a
  /// check that does not name it is a number without a load path.
  final String? lateralCaseName;

  /// The two weights the resisting side was built from, kN, kept so a row can
  /// print the sum and not only its total: the axial, the pad and the soil on
  /// it, and the reader can see which of the three made the difference.
  final double? padWeightKN;
  final double? soilWeightKN;

  /// The axial plus the two weights: what both checks resist with. Null when
  /// any of the three is missing, because a weight that is not recorded is not
  /// a weight of zero: leaving the pad or the soil out reads as a footing
  /// lighter than it is, which is short on both checks, not conservative.
  double? get resistingKN =>
      (axialKN == null || padWeightKN == null || soilWeightKN == null)
      ? null
      : axialKN! + padWeightKN! + soilWeightKN!;

  /// e = M / N, the eccentricity of the resultant, m, and e/B across the
  /// footing. A PASS on the factor alone hides how close the footing is to
  /// lifting off one edge: at e = B/6 the pressure reaches zero at the toe, and
  /// past it the base is in partial contact. Both are printed beside the verdict
  /// for that reason - the factor says the footing holds, e/B says by how much.
  double? get eccentricityM =>
      (momentKNm == null || resistingKN == null || resistingKN! == 0)
          ? null
          : momentKNm! / resistingKN!;

  double? eccentricityOverB(double? footingBM) =>
      (eccentricityM == null || footingBM == null || footingBM == 0)
          ? null
          : eccentricityM! / footingBM;

  bool get computed => sliding.verdict != CheckVerdict.notComputed;
}

/// The two checks, each against its own factor.
///
/// Sliding: the resistance is mu * N, the demand is H, and the factor is the
/// engineer's - the check passes when mu * N >= factor * H.
/// Overturning: the resisting moment is N * B / 2 about the toe, the driving
/// moment is the one that came down the frame, and the check passes when
/// N * B / 2 >= factor * M.
///
/// A footing that fails either one is reported as failing. It is not enlarged
/// until it passes: a footing that grows hides a building whose equilibrium is
/// marginal, and that is a decision for the engineer reading the sheet.
FootingEquilibrium footingEquilibrium({
  required double? axialKN,
  required double? horizontalKN,
  required double? overturningMomentKNm,
  required double? footingBM,
  double? padWeightKN,
  double? soilWeightKN,
  String? lateralCaseName,
  required double? frictionCoefficient,
  required double? requiredSlidingFactor,
  required double? requiredOverturningFactor,
}) {
  // The names of the missing numbers are keys, not sentences: an engine that
  // carries its own Arabic cannot be counted or corrected from one place, and
  // the guard on lib/engine refuses a new Arabic line for that reason.
  Check notComputed(String key, List<String> missing) => Check(
        nameKey: key,
        verdict: CheckVerdict.notComputed,
        source: kEquilibriumSource,
        noteEn:
            enf('not computed: {0} not stated', <String>[missing.join(', ')]),
        noteAr: arf('not computed: {0} not stated', <String>[
          missing.map((String k) => arf(k, const <String>[])).join(
                arf(' and ', const <String>[]),
              ),
        ]),
      );

  // The horizontal load is named with the two clauses that decide how it is
  // distributed, because it is not a number the footing can form for itself:
  // ECP 201-2012 8-7-3-2-3 item 5, p.138 distributes the storey forces over the
  // lateral elements by their actual stiffness, and 8-7-3-2-4, p.138-139 adds
  // the torsional amplification d = 1.0 + 0.6 (x / L_e) with both signs. An
  // equal share drops the torsion and is on the unsafe side, so the row says
  // what is missing and why it is not there yet.
  const String horizontalKey =
      'the horizontal load (by stiffness, 8-7-3-2-3 p.138, with the torsion of '
      '8-7-3-2-4 p.138-139)';
  final List<String> slidingMissing = <String>[
    if (axialKN == null) 'the axial',
    if (horizontalKN == null) horizontalKey,
    if (frictionCoefficient == null) 'the friction coefficient',
    if (requiredSlidingFactor == null) 'the required sliding factor',
    if (padWeightKN == null) 'the footing self weight',
    if (soilWeightKN == null) 'the soil weight on the footing',
  ];
  final List<String> overturningMissing = <String>[
    if (axialKN == null) 'the axial',
    if (overturningMomentKNm == null) 'the overturning moment',
    if (footingBM == null) 'the footing dimension',
    if (requiredOverturningFactor == null) 'the required overturning factor',
    if (padWeightKN == null) 'the footing self weight',
    if (soilWeightKN == null) 'the soil weight on the footing',
  ];

  // Uplift is its own fact and it gets its own sentence. A footing that lifts
  // off under 0.90D - E_v has no friction to slide on and no weight to resist
  // overturning, and "the check failed" leaves the reader guessing which.
  final bool uplift = axialKN != null && axialKN <= 0;
  String upliftNote(bool arabic) {
    final String ax = axialKN!.toStringAsFixed(1);
    return arabic
        ? arf(
            'uplift: the axial under the seismic combination is {0} kN, so there '
            'is no friction to resist sliding and no weight to resist '
            'overturning',
            <String>[ax],
          )
        : enf(
            'uplift: the axial under the seismic combination is {0} kN, so there '
            'is no friction to resist sliding and no weight to resist '
            'overturning',
            <String>[ax],
          );
  }

  // What the two checks resist with, as a value that is either a number or
  // absent. Both checks are built from this and from the missing lists, so an
  // input the caller did not have comes back as a named row and never as a
  // null assertion: the row is what the engineer reads, and a crash is what he
  // cannot read.
  final double? resisting =
      (axialKN == null || padWeightKN == null || soilWeightKN == null)
      ? null
      : axialKN + padWeightKN + soilWeightKN;

  final Check sliding = (slidingMissing.isNotEmpty || resisting == null)
      ? notComputed('Sliding at the footing, 8-8-2-4', slidingMissing)
      : _check(
          key: 'Sliding at the footing, 8-8-2-4',
          capacity: frictionCoefficient! * resisting,
          demand: requiredSlidingFactor! * horizontalKN!,
          unit: 'kN',
        );
  final Check overturning = (overturningMissing.isNotEmpty || resisting == null)
      ? notComputed('Overturning at the footing, 8-8-2-4', overturningMissing)
      : _check(
          key: 'Overturning at the footing, 8-8-2-4',
          capacity: resisting * footingBM! / 2,
          demand: requiredOverturningFactor! * overturningMomentKNm!,
          unit: 'kN·m',
        );

  // The kern, from the same two numbers the row prints: e = M / N and e/B.
  final double? eM =
      (overturningMomentKNm == null || resisting == null || resisting == 0)
      ? null
      : overturningMomentKNm! / resisting;
  final double? eRatio = (eM == null || footingBM == null || footingBM == 0)
      ? null
      : eM / footingBM!;
  final bool? outside = eRatio == null ? null : eRatio > 1 / 6;
  String kernNote(bool arabic) => arabic
      ? arf(
          'الناتج خارج نواة القاعدة تحت الحالة الجانبية: {0} > 1/6. البند '
          '6-7-2-1، ص.6-69، يفترض توزيع ضغط خطيًّا على كامل القاعدة، ولا '
          'تتضمن الطبعة 2025 حكمًا لحالة ارتفاع جزء من القاعدة عن التربة، فلا '
          'يُحسب ضغط هنا. القرار للمهندس.',
          <String>[eRatio!.toStringAsFixed(3)],
        )
      : enf(
          'the resultant is outside the kern under the lateral case: {0} > 1/6. '
          '6-7-2-1, p.6-69, assumes a linear pressure distribution over the '
          'whole base and carries no rule for the case where part of the base '
          'lifts off the soil, so no pressure is computed here. The decision is '
          'the engineer\'s.',
          <String>[eRatio!.toStringAsFixed(3)],
        );
  final Check kern = eRatio == null
      ? Check(
          nameKey: 'Resultant against the kern, lateral case',
          verdict: CheckVerdict.notComputed,
          source: kEquilibriumSource,
          noteEn:
              'the eccentricity or the footing size is not held, so the kern '
              'was not measured',
          noteAr: 'اللامركزية أو مقاس القاعدة غير متاح، فلم تُقَس النواة',
        )
      : outside!
      ? Check(
          nameKey: 'Resultant against the kern, lateral case',
          verdict: CheckVerdict.review,
          source: kEquilibriumSource,
          value: eRatio,
          limit: 1 / 6,
          unit: '-',
          noteEn: kernNote(false),
          noteAr: kernNote(true),
        )
      : Check(
          nameKey: 'Resultant against the kern, lateral case',
          verdict: CheckVerdict.pass,
          source: kEquilibriumSource,
          value: eRatio,
          limit: 1 / 6,
          unit: '-',
          noteEn: 'e/B ${eRatio.toStringAsFixed(3)} is inside the kern, so the '
              'base is wholly in compression',
          noteAr: 'e/B ${eRatio.toStringAsFixed(3)} داخل نواة القاعدة، فالقاعدة '
              'كلها تحت ضغط',
        );

  if (uplift) {
    return FootingEquilibrium(
      sliding: Check(
        nameKey: 'Sliding at the footing, 8-8-2-4',
        verdict: CheckVerdict.fail,
        source: kEquilibriumSource,
        noteEn: upliftNote(false),
        noteAr: upliftNote(true),
      ),
      overturning: Check(
        nameKey: 'Overturning at the footing, 8-8-2-4',
        verdict: CheckVerdict.fail,
        source: kEquilibriumSource,
        noteEn: upliftNote(false),
        noteAr: upliftNote(true),
      ),
      kern: kern,
      outsideKern: outside,
      eccentricityRatio: eRatio,
      horizontalKN: horizontalKN,
      axialKN: axialKN,
      momentKNm: overturningMomentKNm,
      lateralCaseName: lateralCaseName,
      padWeightKN: padWeightKN,
      soilWeightKN: soilWeightKN,
    );
  }

  return FootingEquilibrium(
    sliding: sliding,
    overturning: overturning,
    kern: kern,
    outsideKern: outside,
    eccentricityRatio: eRatio,
    horizontalKN: horizontalKN,
    axialKN: axialKN,
    momentKNm: overturningMomentKNm,
    lateralCaseName: lateralCaseName,
    padWeightKN: padWeightKN,
    soilWeightKN: soilWeightKN,
  );
}

Check _check({
  required String key,
  required double capacity,
  required double demand,
  required String unit,
}) {
  // A demand of zero is not a comparison: nothing is being asked of the
  // footing, and a green mark on it would be a verdict on a question nobody
  // asked.
  final CheckVerdict verdict = demand <= 0
      ? CheckVerdict.notApplicable
      : (capacity + 1e-9 >= demand ? CheckVerdict.pass : CheckVerdict.fail);
  return Check(
    nameKey: key,
    verdict: verdict,
    source: kEquilibriumSource,
    value: capacity,
    limit: demand,
    unit: unit,
  );
}

/// The one line the footing page owes the reader about these two checks:
/// whether they are computed, and when they are not, what they wait for.
///
/// Built from the design's own rows and not from a flag, so it cannot say
/// "computed" over a page that prints NOT COMPUTED. The two clause numbers are
/// in the sentence because they decide how the horizontal load is distributed,
/// and that distribution is the whole reason an equal share was refused.
String footingEquilibriumLine(Iterable<FootingEquilibrium?> rows) {
  final bool computed = rows.any(
    (FootingEquilibrium? e) => e != null && e.computed,
  );
  if (computed) {
    return enf(
      'Sliding and overturning at the footing are computed on the horizontal '
      'load distributed over the lateral elements by their stiffness, with the '
      'torsional amplification of 8-7-3-2-4, p.138-139.',
      const <String>[],
    );
  }
  return enf(
    'Sliding and overturning at the footing are not computed: the distribution '
    'of the horizontal load over the lateral elements by their stiffness '
    '(8-7-3-2-3 item 5, p.138), with the torsional amplification of 8-7-3-2-4, '
    'p.138-139, has not reached this footing. The gap is the wiring, not the '
    'input.',
    const <String>[],
  );
}
