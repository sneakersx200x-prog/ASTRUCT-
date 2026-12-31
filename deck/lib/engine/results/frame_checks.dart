// The frame's joint rows, as the checks board reads them.
//
// The frame page makes nine rows (allJointChecks) and stores them; the board
// printed three lateral rows of its own and none of the nine the page made, so
// the element the code says the most about was the element the board said the
// least about - and a reader who took the board for the list of everything
// checked read a frame with nothing to answer for.
//
// This is a translation and not a second opinion. A row's state is the state
// the page gave it, the numbers are the numbers it printed, and the sentence is
// the sentence it printed: the board and the page cannot disagree, because
// there is one row and two readers.
import '../design/frame/frame_joint_checks.dart';
import '../design/frame/frame_joints_result.dart';
import 'check.dart';
import 'source_ref.dart';

/// What the board's own vocabulary calls each state of a joint row.
///
/// The five states are not five verdicts, and flattening them loses the two
/// that matter:
///
///   * `advisory` is a clause that prefers rather than requires. It is
///     `review` here - computed, printed, and a question for the engineer. A
///     `fail` on a recommendation tells him his design is wrong when it is not.
///   * `notAsked` is the clause not applying to this member (a limited frame,
///     a compression below 0.04 A_g f_cu). It is `notApplicable`, and it is
///     not a pass: not asked is not passed.
CheckVerdict verdictOfJointState(FrameJointCheckState state) => switch (state) {
  FrameJointCheckState.passed => CheckVerdict.pass,
  FrameJointCheckState.failed => CheckVerdict.fail,
  FrameJointCheckState.advisory => CheckVerdict.review,
  FrameJointCheckState.notAsked => CheckVerdict.notApplicable,
  FrameJointCheckState.notComputed => CheckVerdict.notComputed,
};

/// One board row per joint row the frame page made.
List<Check> frameChecks(
  List<FrameJointRow> rows, {
  String elementId = 'frame',
}) => <Check>[
  for (final FrameJointRow r in rows)
    Check(
      id: 'joint_${r.key}',
      elementId: elementId,
      // The page's own key, resolved by the same dictionary the page resolves
      // it with: `arOf` on the board, `tr` on the page, one entry.
      nameKey: r.text,
      verdict: verdictOfJointState(r.state),
      // The clause and the printed page the row carries, so two clauses can
      // never be printed under one number.
      source: SourceRef.code(r.clause, page: r.page),
      value: r.value,
      limit: r.limit,
      unit: r.unit,
      atMost: r.atMost,
      // Both sentences, resolved where the row was made. The row is a screen
      // row: its note comes from the screen's dictionary, so it is carried and
      // not looked up again in the document's.
      noteEn: r.noteEn,
      noteAr: r.noteAr,
    ),
];
