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
const SourceRef kEquilibriumSource = SourceRef.code201('8-8-2-4', page: 'p.151');

/// The footing's own equilibrium, from numbers that are stated or absent.
class FootingEquilibrium {
  const FootingEquilibrium({
    required this.sliding,
    required this.overturning,
    required this.horizontalKN,
    required this.axialKN,
    required this.momentKNm,
  });

  final Check sliding;
  final Check overturning;

  /// The numbers the two checks used, kept so the sheet can print the division
  /// and not only its answer.
  final double? horizontalKN;
  final double? axialKN;
  final double? momentKNm;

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
    noteEn: enf('not computed: {0} not stated', <String>[missing.join(', ')]),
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
  ];
  final List<String> overturningMissing = <String>[
    if (axialKN == null) 'the axial',
    if (overturningMomentKNm == null) 'the overturning moment',
    if (footingBM == null) 'the footing dimension',
    if (requiredOverturningFactor == null) 'the required overturning factor',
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

  final Check sliding = slidingMissing.isNotEmpty
      ? notComputed('Sliding at the footing, 8-8-2-4', slidingMissing)
      : _check(
          key: 'Sliding at the footing, 8-8-2-4',
          capacity: frictionCoefficient! * axialKN!,
          demand: requiredSlidingFactor! * horizontalKN!,
          unit: 'kN',
        );
  final Check overturning = overturningMissing.isNotEmpty
      ? notComputed('Overturning at the footing, 8-8-2-4', overturningMissing)
      : _check(
          key: 'Overturning at the footing, 8-8-2-4',
          capacity: axialKN! * footingBM! / 2,
          demand: requiredOverturningFactor! * overturningMomentKNm!,
          unit: 'kN·m',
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
      horizontalKN: horizontalKN,
      axialKN: axialKN,
      momentKNm: overturningMomentKNm,
    );
  }

  return FootingEquilibrium(
    sliding: sliding,
    overturning: overturning,
    horizontalKN: horizontalKN,
    axialKN: axialKN,
    momentKNm: overturningMomentKNm,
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
    'Sliding and overturning at the footing are not computed yet: they need the '
    'horizontal load, distributed over the lateral elements by their stiffness '
    '(8-7-3-2-3 item 5, p.138) with the torsional amplification of 8-7-3-2-4, '
    'p.138-139, and that load is not wired to the footing.',
    const <String>[],
  );
}
