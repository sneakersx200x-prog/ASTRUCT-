// A beam's checks, in the shape every other element's checks are in.
//
// The beam's design returns numbers, and the member page printed them as
// label/value pairs with no limit and no verdict: the verification tab had
// nothing to list for the element an engineer designs most. A building whose
// beams were all designed read as a building with no beam checks at all.
//
// Every row here is a comparison the engine already made, read off `BeamResult`
// - the result the design was chosen from, not a copy of it. The value is the
// demand, the limit is what the engine held it to, and the clause is the
// equation the engine's own source cites for it. No row carries a clause this
// file invented, and a comparison the engine does not make is not printed.
import '../../results/check.dart';
import '../../results/source_ref.dart';
import '../torsion/torsion_engine.dart';
import 'beam_engine.dart';

/// The torsion engine states its verdict as one of three words, the way the
/// app words a verdict, rather than as the enum every other engine returns.
CheckVerdict _torsionVerdict(String v) => switch (v) {
  'PASS' => CheckVerdict.pass,
  'FAIL' => CheckVerdict.fail,
  'REVIEW' => CheckVerdict.review,
  _ => CheckVerdict.notComputed,
};

/// The beam's checks: the seven comparisons its design makes.
List<Check> beamChecks(BeamResult r, {String elementId = ''}) {
  Check row({
    required String id,
    required String name,
    required double? value,
    required double? limit,
    required String unit,
    required SourceRef source,
    bool atMost = true,
    String noteEn = '',
  }) => Check(
    id: id,
    elementId: elementId,
    nameKey: name,
    value: value,
    limit: limit,
    unit: unit,
    verdict: verdictAgainst(value: value, limit: limit, atMost: atMost),
    source: source,
    noteEn: noteEn,
    atMost: atMost,
  );

  final BearingAtSupport? bearing = r.bearing;
  final LateralSlenderness? lateral = r.lateral;
  final TorsionDesign? torsion = r.torsion;

  return <Check>[
    // The two faces carry different capacities: the top steel sits on the
    // stirrup with a bar under it, so its lever arm is shorter and the hogging
    // moment is judged against the smaller limit.
    row(
      id: 'flexure_sagging',
      name: 'Sagging moment at midspan',
      value: r.muBottom,
      limit: r.muLimBottom,
      unit: 'kNm',
      source: const SourceRef.method('the section capacity at the bottom face'),
    ),
    row(
      id: 'flexure_hogging',
      name: 'Hogging moment at the support',
      value: r.muTop,
      limit: r.muLimTop,
      unit: 'kNm',
      source: const SourceRef.method('the section capacity at the top face'),
    ),
    // Eq 4-27's ceiling: above it the concrete is the failure, and no stirrup
    // spacing saves the section.
    row(
      id: 'shear_stress',
      name: 'Shear stress against the section ceiling',
      value: r.q,
      limit: r.qUmax,
      unit: 'N/mm2',
      source: const SourceRef.code('Eq 4-27'),
    ),
    // No stirrup-spacing row. The design applies MIN(sCalc, sMax), so a row
    // comparing sCalc with sMax reports a failure on every beam that needs less
    // stirrup steel than the maximum allows - 761 mm "against" a 200 mm cap, on
    // a beam whose stirrups are placed at 200. A row that always passes, or
    // always fails, is not a comparison: the design's own spacing is a fact
    // about the section, not a check of it.
    // The reaction against what the support's loaded area carries.
    row(
      id: 'bearing',
      name: 'Bearing at the support',
      value: bearing?.reactionKN,
      limit: bearing?.capacityKN,
      unit: 'kN',
      source: const SourceRef.method(
        'the loaded area against the area that resists it',
      ),
    ),
    // The unbraced length against the limit the section's own proportions give.
    row(
      id: 'lateral',
      name: 'Lateral restraint of the compression face',
      value: lateral?.unbracedMm,
      limit: lateral?.limitMm,
      unit: 'mm',
      source: SourceRef.method(lateral?.term ?? 'the unbraced length'),
    ),
    // The steel the section holds against the most the clause allows.
    row(
      id: 'steel_limit',
      name: 'Longitudinal steel against the maximum',
      value: r.steelProvidedMm2,
      limit: r.steelLimitMm2,
      unit: 'mm2',
      source: const SourceRef.method('the steel the section holds'),
    ),
    // Torsion carries the engine's own verdict: a refused torsion design is not
    // a comparison this file may judge.
    if (torsion != null)
      Check(
        id: 'torsion',
        elementId: elementId,
        nameKey: 'Torsion',
        value: torsion.torsionAppliedKNm,
        limit: torsion.torsionDesignKNm,
        unit: 'kNm',
        verdict: _torsionVerdict(torsion.verdict),
        source: SourceRef.method(
          torsion.reason.isEmpty ? 'the torsion design' : torsion.reason,
        ),
        atMost: true,
      ),
  ];
}
