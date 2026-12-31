// The slab's deflection, as one row the screens read.
//
// `slab_deflection.dart` computes the panel's deflection and `slab_two_way.dart`
// carries the result on `TwoWayDesign.deflection`. Nothing turned it into a
// check, so a panel whose deflection was computed and a panel whose deflection
// was never computed both reached the verification list with no row at all -
// the reader saw a slab with five green rows and no deflection among them.
//
// The limits are the five of cl. 4-3-1-2, printed p.4-63 (PDF 143) and read at
// 900 dpi, each one recorded in `docs/references/ch4-page-reads.tsv` rows 87-88
// and `docs/clause-readings.md` rows 318-320:
//
//   a/1 L/250 (Eq 4-74)   the total, beams and slabs, one-way and two-way
//   a/2 L/450 (Eq 4-75)   the total, cantilevers
//   b   L/360 (Eq 4-76)   the instantaneous part under live load,
//                         Delta_L = Delta_(D+L) - Delta_D (Eq 4-77)
//   c   L/480 (Eq 4-78)   the part added after the finishes, adjoining
//                         elements that are affected by the deflection
//       L/240 (Eq 4-79)   the same part, adjoining elements not affected
//
// The table of Table (4-10) is on p.4-65 under cl. 4-3-1-3-1 (printed p.4-64):
// it is the exemption from calculating, and it is not this row. This row is the
// calculation, and it says NOT COMPUTED rather than passing when a value it
// needs is not entered.
//
// **No Arabic in this file.** The row's sentences are dictionary keys, English
// side and Arabic side, and the screen prints whichever the page runs in:
// `engine_language_guard_test` holds every engine file to a ceiling, and a new
// one is allowed none.
import '../../results/check.dart';
import '../../results/source_ref.dart';
import '../../../l10n/l10n.dart';
import 'slab_deflection.dart';
import 'slab_two_way.dart';

/// The clause and page the limits are printed on.
const SourceRef kSlabDeflectionSource = SourceRef.code(
  '4-3-1-2',
  page: '4-63',
  note: 'the five limits read at 900 dpi; ch4-page-reads.tsv rows 87-88',
);

/// The project key that holds the sustained part of the live load. The print
/// names the quantity and gives it no value, so an absent key is not zero.
const String kSustainedLiveFractionKey = 'the sustained part of the live load';

/// The fill-in for a panel the calculation could not be given the numbers for.
const String kSlabDeflectionInputsFillIn =
    'the panel\'s own inputs: a span, a thickness, an effective depth, a '
    'grade, the steel it carries, its service moment and its two service loads';

/// Why a panel with no deflection has none, in the row's words.
const String kSlabDeflectionNotComputedNote =
    'the deflection of this panel is not computed: one of the numbers the '
    'calculation needs is not held, and a deflection built on a stand-in '
    'number would be a number about another slab';

/// Why an exempt panel carries no number, in the row's words. The span/depth
/// rule is the exemption, so the code asks for no calculation - and an exempt
/// panel is not a measured one, which is why the row is NOT APPLICABLE and not
/// a pass.
const String kSlabDeflectionExemptNote =
    'the deflection of this panel is not calculated: the span/depth rule of '
    'Table (4-10), cl. 4-3-1-3-1, exempts it, so the code asks for no '
    'calculation. Exempt is not measured, and it is not a pass';

/// The state of a panel whose instantaneous part is computed and whose total is
/// not: {0} the instantaneous deflection, {1} the L/360 limit it is held to.
/// The assumptions behind the numbers are the row's own list, printed behind a
/// disclosure and not inside this sentence.
const String kSlabDeflectionNoSustainedNote =
    'the total is not computed: Eq 4-80 adds the after-finishes part, built on '
    'the sustained share of the live load, which the print leaves to the '
    'designer. The instantaneous part is {0} mm against {1} mm (L/360, '
    'Eq 4-76).';

/// The row's line when the whole calculation ran: {0} the instantaneous
/// deflection, {1} the after-finishes part, {2} their sum, {3} the total limit,
/// {4} the instantaneous live part, {5} its L/360 limit.
///
/// The numbers are slots and not a sentence built here: the English side and the
/// Arabic side are two entries of the dictionary with the same slots, and an
/// English clause inside the Arabic line is the defect this shape prevents.
const String kSlabDeflectionNote =
    'the total: {0} mm instantaneous + {1} mm after the finishes = {2} mm '
    'against {3} mm (L/250, Eq 4-74)\n'
    'the instantaneous part under live load: {4} mm against {5} mm (L/360, '
    'Eq 4-76)';

/// One panel's deflection: the total against L/250, the instantaneous live part
/// against L/360, and the after-finishes part against L/480 and L/240.
///
/// The verdict is the worst of them, and a part that was not computed is never
/// a pass: `totalOk` is false while the after-finishes part is unknown, because
/// the L/250 is a limit on a sum this row does not have.
Check slabDeflectionCheck({
  required TwoWayDesign design,
  String elementId = '',
}) {
  const String name = 'Deflection';

  // The exemption comes first, before the deflection is looked at: a panel the
  // span/depth rule covers needs no calculation, and without this branch the
  // row printed NOT COMPUTED with a fill-in naming inputs the code does not
  // want - a demand for numbers that would change nothing. The verdict is
  // NOT APPLICABLE: the code exempted the panel, the engine measured nothing.
  if (design.deflectionState == SlabDeflectionState.exempt) {
    return Check(
      id: 'deflection',
      elementId: elementId,
      nameKey: name,
      verdict: CheckVerdict.notApplicable,
      source: kSlabDeflectionSource,
      unit: 'mm',
      noteEn: kSlabDeflectionExemptNote,
      noteAr: arOf(kSlabDeflectionExemptNote),
    );
  }

  final SlabPanelDeflection? d = design.deflection;
  if (d == null) {
    return Check(
      id: 'deflection',
      elementId: elementId,
      nameKey: name,
      verdict: CheckVerdict.notComputed,
      source: kSlabDeflectionSource,
      unit: 'mm',
      fillInEn: kSlabDeflectionInputsFillIn,
      fillInAr: arOf(kSlabDeflectionInputsFillIn),
      noteEn: kSlabDeflectionNotComputedNote,
      noteAr: arOf(kSlabDeflectionNotComputedNote),
    );
  }

  final double? incr = d.deltaIncrementalMm;
  final String total = d.deltaTotalMm.toStringAsFixed(1);
  final String live = d.deltaLiveInstantMm.toStringAsFixed(1);
  final String liveLimit = d.limitLiveInstantMm.toStringAsFixed(1);

  if (incr == null) {
    final List<String> args = <String>[total, liveLimit];
    return Check(
      id: 'deflection',
      elementId: elementId,
      nameKey: name,
      verdict: CheckVerdict.notComputed,
      source: kSlabDeflectionSource,
      unit: 'mm',
      // A cell that holds nothing rather than a zero: the total is not
      // computed here, and `0.0 mm` would be a number about a slab that does
      // not deflect at all. The instantaneous part is in the note, where it
      // says which part of the total it is.
      value: d.deltaTotalMm > 0 ? d.deltaTotalMm : null,
      valueText: d.deltaTotalMm > 0 ? '$total mm' : '',
      fillInEn: kSustainedLiveFractionKey,
      fillInAr: arOf(kSustainedLiveFractionKey),
      noteEn: _fill(kSlabDeflectionNoSustainedNote, args),
      noteAr: arFill(kSlabDeflectionNoSustainedNote, args),
      assumptionsEn: <String>[for (final SlabDeflectionNote n in d.notes) n.en()],
      assumptionsAr: <String>[for (final SlabDeflectionNote n in d.notes) n.ar()],
    );
  }

  final double sum = totalDeflectionMm(
    deltaDeadLiveMm: d.deltaTotalMm,
    deltaIncrementalMm: incr,
  );
  final CheckVerdict totalVerdict = verdictAgainst(
    value: sum,
    limit: d.limitTotalMm,
  );
  final CheckVerdict liveVerdict = verdictAgainst(
    value: d.deltaLiveInstantMm,
    limit: d.limitLiveInstantMm,
  );
  final CheckVerdict verdict = _worst(<CheckVerdict>[totalVerdict, liveVerdict]);
  final List<String> args = <String>[
    total,
    incr.toStringAsFixed(1),
    sum.toStringAsFixed(1),
    d.limitTotalMm.toStringAsFixed(1),
    live,
    liveLimit,
  ];
  final List<String> assumptionsEn = <String>[
    for (final SlabDeflectionNote n in d.notes) n.en(),
  ];
  final List<String> assumptionsAr = <String>[
    for (final SlabDeflectionNote n in d.notes) n.ar(),
  ];

  return Check(
    id: 'deflection',
    elementId: elementId,
    nameKey: name,
    verdict: verdict,
    source: kSlabDeflectionSource,
    value: sum,
    limit: d.limitTotalMm,
    unit: 'mm',
    // One decimal in the cell and in the sentence.
    valueText: '${sum.toStringAsFixed(1)} mm',
    limitText: '${d.limitTotalMm.toStringAsFixed(1)} mm',
    atMost: true,
    evidence: CheckEvidence.calculation,
    noteEn: _fill(kSlabDeflectionNote, args),
    noteAr: arFill(kSlabDeflectionNote, args),
    assumptionsEn: assumptionsEn,
    assumptionsAr: assumptionsAr,
  );
}

/// The English side with its slots filled: the Arabic side goes through
/// [arFill], which reads the same sentence out of the dictionary.
String _fill(String key, List<String> args) {
  var out = key;
  for (var i = 0; i < args.length; i++) {
    out = out.replaceAll('{$i}', args[i]);
  }
  return out;
}

/// The worse of two verdicts, with the order the states carry: a failure is
/// worse than a question, and a question worse than a pass.
CheckVerdict _worst(List<CheckVerdict> states) {
  int rank(CheckVerdict v) => switch (v) {
    CheckVerdict.fail => 4,
    CheckVerdict.review => 3,
    CheckVerdict.notComputed => 2,
    CheckVerdict.notChecked => 2,
    CheckVerdict.silent => 1,
    CheckVerdict.notApplicable => 1,
    CheckVerdict.pass => 0,
  };
  var worst = states.first;
  for (final CheckVerdict v in states) {
    if (rank(v) > rank(worst)) worst = v;
  }
  return worst;
}
