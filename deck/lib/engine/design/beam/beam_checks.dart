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

import '../../../l10n/l10n.dart';
import '../../results/check.dart';
import '../../results/crack_card.dart';
import '../../results/source_ref.dart';
import '../loads/beam_loads.dart';
import 'beam_deflection_for_line.dart';
import '../torsion/torsion_engine.dart';
import 'beam_engine.dart';



/// cl 6-8-2-3-1 (ب) on a beam the clause does not cover, in Arabic.
///
/// The same sentence in English. It was the Arabic constant in both slots, so
/// an English screen printed Arabic under a NOT APPLICABLE row - the mirror of
/// the note that printed English under an Arabic one.
const String kBeamDuctilityNoteEn =
    'clause 6-8-2-3-1 is written for a beam in a frame detailed for adequate '
    'ductility, and this beam is not one';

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
      noteKey: ductile
          ? 'the clause asks for at least half: {0} kNm positive against {1} kNm '
                'negative at the face'
          : kBeamDuctilityNoteEn,
      noteArgs: ductile
          ? <String>[
              r.muLimBottom.toStringAsFixed(1),
              r.muLimTop.toStringAsFixed(1),
            ]
          : const <String>[],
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
      noteKey: ductile
          ? 'the quarter is met on the steel the engine holds, and the ratio is '
                '1.00 because no curtailment is drawn: the span carries the same '
                'steel as the face. REVIEW until a cut is represented'
          : kBeamDuctilityNoteEn,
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
      noteKey: 'the sagging moment at midspan against what the bottom face '
          'carries at its own depth',
    ),
    row(
      id: 'flexure_hogging',
      name: 'Hogging moment at the support',
      value: r.muTop,
      limit: r.muLimTop,
      unit: 'kNm',
      source: const SourceRef.method('the section capacity at the top face'),
      noteKey: 'the hogging moment at the support against what the top face '
          'carries at its own depth, and that depth is the shorter of the two '
          'because the top bars sit on a bar',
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
      noteKey: 'the shear stress against the ceiling Eq 4-27 sets: above it the '
          'concrete is what fails, and no stirrup spacing saves the section',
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
      noteKey: 'the steel the section holds against the most the clause allows '
          'in the same section',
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

List<Check> beamRowsFor(BeamLineDesign design, String name) => <Check>[
  ...beamChecks(design.design.result!, elementId: name),
  beamDeflectionCheck(spans: design.deflections, elementId: name),
  // The rows the page asks of the section and the engine's own list does not
  // carry: the moment the section actually carries against the moment it was
  // designed for, the balanced limit, and the crack width. The page built these
  // by hand, so the tab, the card and the page were three sets of rows for one
  // member - the card counted the tab's nine while the page showed a failure
  // the nine did not contain. One list is the fix, and this is that list.
  Check(
    nameKey: 'Moment capacity',
    value: design.design.muCarriedKNm,
    limit: design.design.muKNm,
    provided: design.design.muCarriedKNm,
    requirement: design.design.muKNm,
    unit: 'kNm',
    verdict: design.design.momentCapacityAdequate
        ? CheckVerdict.pass
        : CheckVerdict.fail,
    source: const SourceRef.code('4-2-1-2-3'),
    id: 'moment-capacity',
    elementId: name,
    // The utilisation is printed only where it is close enough to matter: a
    // beam on its limit is a decision the reader has to see.
    noteKey: design.design.muKNm <= 0
        ? 'the moment the section carries, over the moment it was designed for'
        : design.design.muCarriedKNm < 1.05 * design.design.muKNm
        ? 'the moment the section carries, over the moment it was designed '
              'for · utilisation {0}%'
        : 'the moment the section carries, over the moment it was designed for',
    noteArgs: design.design.muKNm <= 0 ||
            design.design.muCarriedKNm >= 1.05 * design.design.muKNm
        ? const <String>[]
        : <String>[
            (100 * design.design.muKNm / design.design.muCarriedKNm)
                .toStringAsFixed(0),
          ],
  ),
  // The top face's utilisation: the hogging moment over what the printed top
  // bars carry at dT. The row above does this for the bottom face; the top face
  // had no such row, so a section at 0.96 of its capacity read as a pass with
  // nothing saying how near the edge it was. 1.00 is where the steel runs out,
  // not a clause limit, so the verdict is a plain comparison and the note
  // carries both moments and the width the capacity used: the top face over a
  // support is in tension, so the width is the web's and the flange does not
  // carry it.
  Check(
    nameKey: 'Top face utilisation',
    value: design.design.result == null ||
            design.design.muHogCarriedKNm <= 0
        ? null
        : design.design.result!.muTop / design.design.muHogCarriedKNm,
    limit: design.design.result == null ||
            design.design.muHogCarriedKNm <= 0
        ? null
        : 1.0,
    unit: '',
    verdict: design.design.result == null ||
            design.design.muHogCarriedKNm <= 0
        ? CheckVerdict.notComputed
        : (design.design.result!.muTop / design.design.muHogCarriedKNm <= 1.0
            ? CheckVerdict.pass
            : CheckVerdict.fail),
    source: const SourceRef.code('4-2-1-2-3'),
    id: 'top-face-utilisation',
    elementId: name,
    atMost: true,
    noteKey: design.design.result == null ||
            design.design.muHogCarriedKNm <= 0
        ? 'no printed top bars, so there is no ratio to print'
        : 'the hogging moment over what the printed top bars carry at d = '
              '{0} mm on the web width {1} mm - the top face over a support '
              'is in tension, so the flange does not carry it · {2} kNm over '
              '{3} kNm',
    noteArgs: design.design.result == null ||
            design.design.muHogCarriedKNm <= 0
        ? const <String>[]
        : <String>[
            design.design.dTopMm.toStringAsFixed(0),
            design.design.widthMm.toStringAsFixed(0),
            design.design.result!.muTop.toStringAsFixed(1),
            design.design.muHogCarriedKNm.toStringAsFixed(1),
          ],
  ),
  Check(
    nameKey: 'Balanced limit',
    value: design.design.muLimKNm,
    limit: design.design.muKNm,
    provided: design.design.muLimKNm,
    requirement: design.design.muKNm,
    unit: 'kNm',
    verdict: design.design.insideBalancedLimit
        ? CheckVerdict.pass
        : CheckVerdict.fail,
    source: const SourceRef.code('4-2-1-2-3'),
    id: 'balanced-limit',
    elementId: name,
    noteKey: 'the balanced limit of the section as detailed, over the design '
        'moment: over-reinforcement',
  ),
  ...crackCardChecksOrRefusal(design.design.crack),
];

/// The order a reader wants: what the section carries first, then the details
/// of how it carries it, then the checks that are about the member rather than
/// the section. One order for the page and the tab, because they are one list.
///
/// Ids the order does not name keep their place after the named ones, in the
/// order the engine produced them, so a row added later is never dropped.
List<Check> beamRowsInReadingOrder(List<Check> rows) {
  const List<String> order = <String>[
    'moment-capacity',
    'top-face-utilisation',
    'balanced-limit',
    'steel-max',
    'sagging',
    'hogging',
    'shear',
    'torsion',
    'lateral',
    'bearing',
    'deflection',
  ];
  int rank(Check c) {
    final int i = order.indexOf(c.id);
    return i < 0 ? order.length : i;
  }

  final List<Check> out = List<Check>.of(rows);
  final Map<Check, int> seen = <Check, int>{
    for (int i = 0; i < rows.length; i++) rows[i]: i,
  };
  out.sort((Check a, Check b) {
    final int r = rank(a).compareTo(rank(b));
    return r != 0 ? r : seen[a]!.compareTo(seen[b]!);
  });
  return out;
}

/// The demand against its limit, in the words the page has always printed.
///
/// The decimals are the page's own habits: a moment to a tenth, a crack width
/// to three places, a length or a force in whole numbers when it is whole. One
/// formatter, so a row does not print one way here and another way in the tab.
String beamRowValue(Check c) {
  final double? v = c.value;
  if (v == null) return '';
  final String value = beamNumber(v);
  if (c.limit == null) return c.unit.isEmpty ? value : '$value ${c.unit}';
  return '$value / ${beamNumber(c.limit!)} ${c.unit}';
}

String beamNumber(double v) => v == v.roundToDouble()
    ? v.toStringAsFixed(0)
    : (v.abs() < 1 ? v.toStringAsFixed(3) : v.toStringAsFixed(1));

/// The rows that count against the member: every verdict but a pass and but
/// NOT APPLICABLE.
///
/// A NOT APPLICABLE row is not a judgement on this member - the condition the
/// check tests is not present, so the check never reached it. Counting it as a
/// row that "does not pass" printed a beam as failing four rows when two of the
/// four were rows that do not apply: the card said «4 من 13 صف مش عدّيين» over a
/// page whose only two non-passing rows were a review and a row never computed.
/// The count and the rows are one set, and that set is the rows that carry a
/// judgement. A row that is a gap (code silent, engine not checking) stays
/// counted: a gap is news about the member, not an absence of a question.
/// Whether a row counts against the member: every verdict but a pass and but
/// NOT APPLICABLE. One predicate, so the page's card and the verification tab
/// cannot count the same member two ways.
bool beamRowCounts(CheckVerdict v) =>
    v != CheckVerdict.pass && v != CheckVerdict.notApplicable;

int beamRowsNotPassing(List<Check> rows) =>
    rows.where((Check c) => beamRowCounts(c.verdict)).length;

/// The member's verdict, computed from its rows and never stated beside them.
///
/// The card used to print the fixed claim «كل الفحوصات عدّت» as its name over
/// the count of the rows that did not pass, so a beam with three such rows
/// printed the claim directly above the number three - a verdict wrong in the
/// reassuring direction, and the reader stops at the big sentence. The sentence
/// now comes from the rows, and when it is not all-pass it names how many of
/// each kind, so the sentence and the number describe one set.
///
/// What counts as "not passing" is every verdict that is not pass: a REVIEW row
/// and a NOT COMPUTED row are not passes. The kinds are printed apart because
/// one review and one fail are not the same news.
({String name, String value, CheckVerdict verdict}) beamVerdictFor(
  List<Check> rows,
) {
  if (rows.isEmpty) {
    return (
      name: tr('Not computed'),
      value: tr('no row is computed for this beam'),
      verdict: CheckVerdict.notComputed,
    );
  }
  final int fail = rows.where((Check c) => c.verdict == CheckVerdict.fail).length;
  final int review =
      rows.where((Check c) => c.verdict == CheckVerdict.review).length;
  final int missing =
      rows.where((Check c) => c.verdict == CheckVerdict.notComputed).length;
  // The total is `beamRowsNotPassing`, not a sum written here. The two were the
  // same number computed twice: a row added to the check set with a verdict
  // this sum did not name would be counted in one place and not the other, and
  // the card would print a count beside a sentence that describes a different
  // set. One function, and the sentence reads it.
  final int notPassing = beamRowsNotPassing(rows);
  if (notPassing == 0) {
    return (
      name: tr('All checks pass'),
      value: trf('{0} rows, every one of them a pass',
          <String>['${rows.length}']),
      verdict: CheckVerdict.pass,
    );
  }
  final List<String> kinds = <String>[
    // The same words the rows print, from the verdict itself: the card said
    // «راسب» where the row it counts says «فشل», one state with two words on
    // one page.
    if (fail > 0) '$fail ${CheckVerdict.fail.label()}',
    if (review > 0) '$review ${CheckVerdict.review.label()}',
    if (missing > 0) '$missing ${CheckVerdict.notComputed.label()}',
  ];
  return (
    name: trf('{0} of {1} rows do not pass',
        <String>['$notPassing', '${rows.length}']),
    value: kinds.join(' · '),
    verdict: CheckVerdict.fail,
  );
}
