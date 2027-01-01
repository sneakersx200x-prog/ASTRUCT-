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
    required this.horizontalKN,
    required this.axialKN,
    required this.momentKNm,
    this.lateralCaseName,
    this.padWeightKN,
    this.soilWeightKN,
  });

  final Check sliding;
  final Check overturning;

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
  /// The input the row waits on first, as the id the required-inputs card
  /// places. The names are the ones the missing lists write, so a new one has
  /// to be given a place in `kInputPlaces` or it prints no row.
  String inputFor(List<String> missing) {
    if (missing.isEmpty) return '';
    final String first = missing.first;
    if (first == 'the axial') return 'seismic.axialLoad';
    if (first == 'the overturning moment') return 'seismic.overturningMoment';
    if (first == 'the friction coefficient') return 'seismic.friction';
    if (first == 'the required sliding factor') return 'seismic.factors';
    if (first == 'the required overturning factor') return 'seismic.factors';
    if (first == 'the footing dimension') return 'footing.dimension';
    if (first == 'the footing self weight') return 'footing.selfWeight';
    if (first == 'the soil weight on the footing') return 'footing.selfWeight';
    if (first.startsWith('the horizontal load')) {
      return 'seismic.horizontalLoad';
    }
    return '';
  }

  // The horizontal load is named with the two clauses that decide how it is
  // distributed, because it is not a number the footing can form for itself:
  // ECP 201-2012 8-7-3-2-3 item 5, p.137 distributes the storey forces over the
  // lateral elements by their actual stiffness, and 8-7-3-2-4, p.138-139 adds
  // the torsional amplification d = 1.0 + 0.6 (x / L_e) with both signs. An
  // equal share drops the torsion and is on the unsafe side, so the row says
  // what is missing and why it is not there yet.
  /// True when the footing has no horizontal force AND no overturning moment:
  /// nobody ran a wind case or a seismic case for the building. That is not an
  /// input the engineer is missing - it is a run nobody made - and the two send
  /// a reader to different places.
  final bool noLateralCase = horizontalKN == null && overturningMomentKNm == null;
  const String noCaseKey =
      'no lateral case reached this footing: the project has no wind run and '
      'no seismic run, so there is no horizontal force to check against';

  Check notComputed(String key, List<String> missing, String id) => Check(
        id: id,
        nameKey: key,
        verdict: CheckVerdict.notComputed,
        source: kEquilibriumSource,
        // The first thing the row is missing is the thing the card offers to
        // open: a row that lists four numbers and a button to the first of them
        // is a row the reader can act on, and the other three appear as the
        // list shortens.
        needsInput: inputFor(missing),
        noteEn: noLateralCase
            ? enf(noCaseKey, const <String>[])
            : enf('not computed: {0} not stated', <String>[missing.join(', ')]),
        noteAr: noLateralCase
            ? arf(noCaseKey, const <String>[])
            : arf('not computed: {0} not stated', <String>[
          missing.map((String k) => arf(k, const <String>[])).join(
                arf(' and ', const <String>[]),
              ),
        ]),
      );

  const String horizontalKey =
      'the horizontal load (by stiffness, 8-7-3-2-3 p.137, with the torsion of '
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

  // A pass on the factor is a statement about the whole footing turning over,
  // not about the soil under it. When the resultant sits outside the kern the
  // base is in partial contact, the pressure at the toe is not the pressure
  // this engine computes (it refuses that state), and a green mark beside
  // e/B = 0.324 reads as "the soil is fine". So the row says what the factor
  // checked and what it did not.
  final double? eOverB = (resisting != null &&
          overturningMomentKNm != null &&
          footingBM != null &&
          footingBM != 0)
      ? overturningMomentKNm! / resisting! / footingBM!
      : null;
  final bool outsideKern = eOverB != null && eOverB > 1 / 6 + 1e-9;
  // Four short lines and not one long sentence: where the resultant sits, what
  // the factor asked, what was not computed, and the citation. A reader on a
  // phone gets one idea per line, and the clause number is isolated by `arf`
  // so it prints 6-7-2-1 and not the reverse.
  final String kernNoteEn = outsideKern
      ? <String>[
          enf('the resultant is outside the kern: e/B = {0}, above 1/6', <String>[
            eOverB.toStringAsFixed(3),
          ]),
          'the factor asks whether the footing turns over, not whether the soil '
              'at the toe can carry the pressure',
          'the toe pressure is not computed for the lifted case: cl 6-7-2-1, '
              'p.6-69',
        ].join('\n')
      : '';
  final String kernNoteAr = outsideKern
      ? <String>[
          arf('the resultant is outside the kern: e/B = {0}, above 1/6', <String>[
            eOverB.toStringAsFixed(3),
          ]),
          arf(
            'the factor asks whether the footing turns over, not whether the '
            'soil at the toe can carry the pressure',
            const <String>[],
          ),
          arf(
            'the toe pressure is not computed for the lifted case: cl {0} {1}',
            <String>['6-7-2-1', 'p.6-69'],
          ),
        ].join('\n')
      : '';

  final Check sliding = (slidingMissing.isNotEmpty || resisting == null)
      ? notComputed('Sliding at the footing, 8-8-2-4', slidingMissing, 'sliding')
      : _check(
          id: 'sliding',
          key: 'Sliding at the footing, 8-8-2-4',
          capacity: frictionCoefficient! * resisting,
          demand: requiredSlidingFactor! * horizontalKN!,
          unit: 'kN',
          noteEn: kernNoteEn,
          noteAr: kernNoteAr,
        );
  final Check overturning = (overturningMissing.isNotEmpty || resisting == null)
      ? notComputed(
          'Overturning at the footing, 8-8-2-4', overturningMissing, 'overturning')
      : _check(
          id: 'overturning',
          key: 'Overturning at the footing, 8-8-2-4',
          capacity: resisting * footingBM! / 2,
          demand: requiredOverturningFactor! * overturningMomentKNm!,
          unit: 'kN·m',
          noteEn: kernNoteEn,
          noteAr: kernNoteAr,
        );

  if (uplift) {
    return FootingEquilibrium(
      sliding: Check(
        id: 'sliding',
        nameKey: 'Sliding at the footing, 8-8-2-4',
        verdict: CheckVerdict.fail,
        source: kEquilibriumSource,
        noteEn: upliftNote(false),
        noteAr: upliftNote(true),
      ),
      overturning: Check(
        id: 'overturning',
        nameKey: 'Overturning at the footing, 8-8-2-4',
        verdict: CheckVerdict.fail,
        source: kEquilibriumSource,
        noteEn: upliftNote(false),
        noteAr: upliftNote(true),
      ),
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
    horizontalKN: horizontalKN,
    axialKN: axialKN,
    momentKNm: overturningMomentKNm,
    lateralCaseName: lateralCaseName,
    padWeightKN: padWeightKN,
    soilWeightKN: soilWeightKN,
  );
}

Check _check({
  required String id,
  required String key,
  required double capacity,
  required double demand,
  required String unit,
  String noteEn = '',
  String noteAr = '',
}) {
  // A demand of zero is not a comparison: nothing is being asked of the
  // footing, and a green mark on it would be a verdict on a question nobody
  // asked.
  final CheckVerdict verdict = demand <= 0
      ? CheckVerdict.notApplicable
      : (capacity + 1e-9 >= demand ? CheckVerdict.pass : CheckVerdict.fail);
  return Check(
    id: id,
    nameKey: key,
    verdict: verdict,
    source: kEquilibriumSource,
    value: capacity,
    limit: demand,
    provided: capacity,
    requirement: demand,
    unit: unit,
    noteEn: noteEn,
    noteAr: noteAr,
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
  final List<FootingEquilibrium> all = <FootingEquilibrium>[
    for (final FootingEquilibrium? e in rows)
      if (e != null) e,
  ];
  final bool computed = all.any((FootingEquilibrium e) => e.computed);
  if (computed) {
    return enf(
      'Sliding and overturning at the footing are computed on the horizontal '
      'load distributed over the lateral elements by their stiffness, with the '
      'torsional amplification of 8-7-3-2-4, p.138-139.',
      const <String>[],
    );
  }
  // Two different instructions, and one sentence cannot carry both: "there is
  // no horizontal case" sends the reader to a run, "an input is missing" sends
  // him to a field. The sentence that said the load "is not wired to the
  // footing" was true once and became false the day it was wired - a page that
  // tells a reader to wait for work that is already done is worse than a page
  // that says nothing.
  final bool noCase = all.isNotEmpty &&
      all.every((FootingEquilibrium e) =>
          e.horizontalKN == null && e.momentKNm == null);
  if (noCase) {
    return enf(
      'Sliding and overturning at the footing are not computed: the project has '
      'no wind run and no seismic run, so no lateral case reaches the footing '
      'and there is no horizontal load to check against. Run the wind page or '
      'the seismic page and the two rows fill themselves.',
      const <String>[],
    );
  }
  return enf(
    'Sliding and overturning at the footing are not computed: the row names the '
    'input it is waiting for, and the horizontal load is the one distributed '
    'over the lateral elements by their stiffness (8-7-3-2-3 item 5, p.137) '
    'with the torsional amplification of 8-7-3-2-4, p.138-139.',
    const <String>[],
  );
}
