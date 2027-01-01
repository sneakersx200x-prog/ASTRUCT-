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
import 'dart:math' as math;

import '../../results/check.dart';
import '../../results/source_ref.dart';
import '../torsion/torsion_engine.dart';
import 'beam_engine.dart';



/// cl 6-8-2-3-1 (ب) on a beam the clause does not cover, in Arabic.
///
/// The clause is written for a beam of a frame detailed to adequate ductility,
/// so on every other beam both of its rows are not applicable - and both rows
/// carried this sentence in English only. An Arabic page printed it as it
/// stood, because `Check.note()` falls back to `noteEn` when `noteAr` is empty.
const String kBeamDuctilityNoteAr =
    'البند 6-8-2-3-1 مكتوب لكمرة في إطار مفصّل لمطاولة كافية، والكمرة دي مش كده';

/// The quarter-met row, in Arabic: the ratio is 1.00 because the engine draws
/// no curtailment (the dictionary's word for it is الكمس), so the row is a
/// review of the assumption and not a pass.
const String kBeamQuarterNoteAr =
    'الربع متحقق على التسليح اللي المحرك شايله، والنسبة 1.00 لأن مفيش كمس '
    'مرسوم: البحر شايل نفس تسليح الوش. مراجعة لحد ما الكمس يتمثّل';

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
    String noteKey = '',
    List<String> noteArgs = const <String>[],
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
    noteKey: noteKey,
    noteArgs: noteArgs,
    atMost: atMost,
  );

  final BearingAtSupport? bearing = r.bearing;
  final LateralSlenderness? lateral = r.lateral;
  final TorsionDesign? torsion = r.torsion;

  // cl 6-8-2-3-1 (ب), printed p.6-86 (PDF 279), read on the page: at the face of
  // the support the section's capacity for the POSITIVE moment is not less than
  // 50 % of its capacity for the NEGATIVE moment, and in every case the capacity
  // for either sign in the span is not less than a quarter of the greatest
  // corresponding capacity at the face.
  //
  // The clause is written for a beam of a frame detailed to adequate ductility,
  // so on every other beam both rows are NOT APPLICABLE rather than passed.
  final bool ductile = r.ductileFrameBeam;

  return <Check>[
    // Item (ب), first condition: the positive capacity at the face against half
    // the negative one. Both are section capacities, so the face's positive
    // capacity is the bottom steel's and the negative one is the top steel's -
    // the same two numbers the flexure rows use, compared with each other.
    Check(
      id: 'face_positive_of_negative',
      elementId: elementId,
      nameKey: 'Positive capacity at the face, as a fraction of the negative',
      value: ductile ? r.muLimBottom : null,
      limit: ductile ? 0.5 * r.muLimTop : null,
      unit: 'kNm',
      verdict: ductile
          ? verdictAgainst(
              value: r.muLimBottom,
              limit: 0.5 * r.muLimTop,
              atMost: false,
            )
          : CheckVerdict.notApplicable,
      source: const SourceRef.code('6-8-2-3-1 (ب)', page: '6-86'),
      atMost: false,
      noteEn: ductile
          ? 'the clause asks for at least half: ${r.muLimBottom.toStringAsFixed(1)} '
                'kNm positive against ${r.muLimTop.toStringAsFixed(1)} kNm negative '
                'at the face'
          : kBeamDuctilityNoteAr,
      noteAr: ductile
          ? 'البند بيطلب النص على الأقل: ${r.muLimBottom.toStringAsFixed(1)} '
                'kNm موجب مقابل ${r.muLimTop.toStringAsFixed(1)} kNm سالب '
                'عند الوش'
          : kBeamDuctilityNoteAr,
    ),
    // Item (ب), second condition: the span against a quarter of the face. The
    // engine draws no curtailment, so the span carries the steel the face
    // carries and this ratio is 1.00 by construction, not by design. It is
    // REVIEW, never PASS: a row that went green on its own assumption is the
    // state this todo exists to stop.
    Check(
      id: 'span_resistance_of_face',
      elementId: elementId,
      nameKey: 'Span capacity, as a fraction of the greatest at the face',
      value: ductile ? r.muLimBottom : null,
      limit: ductile ? 0.25 * math.max(r.muLimTop, r.muLimBottom) : null,
      unit: 'kNm',
      verdict: ductile ? CheckVerdict.review : CheckVerdict.notApplicable,
      source: const SourceRef.code('6-8-2-3-1 (ب)', page: '6-86'),
      atMost: false,
      noteEn: ductile
          ? 'the quarter is met on the steel the engine holds, and the ratio is '
                '1.00 because no curtailment is drawn: the span carries the same '
                'steel as the face. REVIEW until a cut is represented'
          : kBeamDuctilityNoteAr,
      noteAr: ductile ? kBeamQuarterNoteAr : kBeamDuctilityNoteAr,
    ),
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
    // A row standing on a width the app assumed is a REVIEW even when the
    // comparison inside it holds: the number is the app's, not the engineer's,
    // and the verdict changes when the width is entered. The page carried that
    // rule and this list did not, so the same bearing read REVIEW on the page
    // and PASS in the tab - one question with two verdicts, which is how the
    // card came to count a set the page did not show.
    Check(
      id: 'bearing',
      elementId: elementId,
      nameKey: 'Bearing at the support',
      value: bearing?.reactionKN,
      limit: bearing?.capacityKN,
      unit: 'kN',
      verdict: bearing == null
          ? CheckVerdict.notComputed
          : r.supportWidthAssumed
          ? CheckVerdict.review
          : verdictAgainst(
              value: bearing.reactionKN,
              limit: bearing.capacityKN,
              atMost: true,
            ),
      source: const SourceRef.method(
        'the loaded area against the area that resists it',
      ),
      atMost: true,
      noteKey: bearing == null
          ? 'cl 4-2-4-1: not checked, the support width is not entered'
          : r.supportWidthAssumed
          ? 'cl 4-2-4-1: the reaction at the support against the concrete '
                'bearing capacity, on {0} mm assumed from the column: the '
                'verdict changes when the width is entered'
          : 'cl 4-2-4-1: the reaction at the support against the concrete '
                'bearing capacity',
      noteArgs: bearing != null && r.supportWidthAssumed
          ? <String>[r.supportWidthMm.toStringAsFixed(0)]
          : const <String>[],
    ),
    // The unbraced length against the limit the section's own proportions give.
    row(
      id: 'lateral',
      // The page's own label for this row, kept as the one name it has: the
      // tab and the page read the same list now, so they cannot carry two.
      name: 'Lateral stability',
      value: lateral?.unbracedMm,
      limit: lateral?.limitMm,
      noteKey: lateral == null
          ? 'cl 6-3-1-7: not checked, the unbraced lateral length is not held'
          : 'cl 6-3-1-7: the unbraced length of the compression zone against '
                'the clause limit, {0}',
      noteArgs: lateral == null ? const <String>[] : <String>[lateral.term],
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
        verdict: torsion.verdict,
        source: SourceRef.method(
          torsion.reason.isEmpty ? 'the torsion design' : torsion.reason,
        ),
        atMost: true,
      ),
  ];
}
