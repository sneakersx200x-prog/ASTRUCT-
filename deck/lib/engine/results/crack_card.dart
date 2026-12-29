// The crack width card, as rows: the width, the limit, the state, and where
// each of the two numbers came from.
//
// cl. 4-3-2 «حالات حدود التشريخ», the equations [4-83] to [4-85] printed on
// p.4-67, and the limit from Table 4-12 on p.4-69. Two numbers, two homes, and
// a row that prints one of them without the other is a number the reader has to
// go and look up.
//
// Four states, not two:
//   pass          the width is inside the limit
//   fail          the width is outside it
//   review        a width came back with no limit to compare it against - the
//                 engine computed something and the code's limit is missing, so
//                 nothing has been checked
//   notComputed   no width: an input is missing, and the refusal names it
//
// Nothing here invents a limit. A zero is not a limit, and a card that prints
// 0.000 mm against 0.00 mm reads as a member that passed.

import '../../l10n/l10n.dart';
import '../design/beam/beam_crack.dart';
import 'check.dart';
import 'source_ref.dart';

/// The clause the check stands on, and the page the equations are printed on.
const String kCrackClause = '4-3-2';
const String kCrackPage = '4-67';

/// Where the limit comes from. The clause says a width shall not exceed
/// w_kmax; the number itself is the table's.
const String kCrackLimitNote =
    'the limit is Table 4-12, p.4-69: w_kmax for the exposure section';

/// Said when a width came back with no limit at all.
const String kCrackNoLimitNote =
    'the engine returned a width with no limit to compare it against, so '
    'nothing has been checked';

/// The rows for a design that may hold no crack check at all.
///
/// A null is not a pass: a design that never ran the check prints the same
/// «not computed» row with its reason, so a screen cannot show an empty card
/// that reads as nothing to report.
List<Check> crackCardChecksOrRefusal(
  BeamCrackResult? result, {
  String elementId = 'beam',
  String id = 'crack',
}) {
  if (result != null) {
    return crackCardChecks(result, elementId: elementId, id: id);
  }
  return <Check>[
    Check(
      nameKey: 'Crack width',
      verdict: CheckVerdict.notComputed,
      value: null,
      limit: null,
      unit: 'mm',
      id: id,
      elementId: elementId,
      noteEn: kCrackNoDesignNote,
      noteAr: tr(kCrackNoDesignNote),
      source: const SourceRef.code(kCrackClause, page: kCrackPage),
    ),
  ];
}

/// Said when the design carries no crack check.
const String kCrackNoDesignNote =
    'the design holds no crack check, so no width was computed';

/// The row a screen prints for one beam's crack check.
List<Check> crackCardChecks(
  BeamCrackResult result, {
  String elementId = 'beam',
  String id = 'crack',
}) {
  final width = result.width;

  // No width: the engine refused, and the refusal is the row's sentence. The
  // value stays null - a zero would compare as a number.
  if (width == null) {
    return <Check>[
      Check(
        nameKey: 'Crack width',
        verdict: CheckVerdict.notComputed,
        value: null,
        limit: null,
        unit: 'mm',
        id: id,
        elementId: elementId,
        noteEn: result.refusal?.key ?? '',
        noteAr: result.refusal?.label() ?? '',
        source: const SourceRef.code(kCrackClause, page: kCrackPage),
      ),
    ];
  }

  // A width with no limit is not a pass. The code's limit is what makes the
  // width a check; without it the number is a measurement, and the row says so.
  if (width.wMaxMm <= 0) {
    return <Check>[
      Check(
        nameKey: 'Crack width',
        verdict: CheckVerdict.review,
        value: width.wkMm,
        limit: null,
        unit: 'mm',
        id: id,
        elementId: elementId,
        noteEn: kCrackNoLimitNote,
        noteAr: tr(kCrackNoLimitNote),
        source: const SourceRef.code(kCrackClause, page: kCrackPage),
      ),
    ];
  }

  return <Check>[
    Check(
      nameKey: 'Crack width',
      verdict: width.passes ? CheckVerdict.pass : CheckVerdict.fail,
      value: width.wkMm,
      limit: width.wMaxMm,
      unit: 'mm',
      id: id,
      elementId: elementId,
      noteEn: kCrackLimitNote,
      noteAr: tr(kCrackLimitNote),
      source: const SourceRef.code(kCrackClause, page: kCrackPage),
    ),
  ];
}
