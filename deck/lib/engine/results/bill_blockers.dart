// Why the bill has lines without a number, and which reason is the big one.
//
// A bill of quantities is only as complete as the designs behind it: a footing
// that was never designed leaves its concrete, its steel, its formwork, its
// excavation, its backfill and its plan area without a figure. That is one
// cause and seven lines, and a reader who is told "thirteen lines without a
// number" learns nothing he can act on. He is told the cause, and how many
// lines it holds back.
//
// The cause is read from the engine's own reasons, not kept in a second table
// here: a reason the engine stops writing stops being counted the same day.
import '../design/quantities/quantity_board.dart';

/// The clause a reason opens with: the cause, before the ", so ..." that says
/// what it costs. `no footing has been designed, so it has no sides to form`
/// and `no footing has been designed, so nothing is excavated for one` are one
/// cause with two costs, and they are counted together.
String reasonClause(String reason) {
  final int comma = reason.indexOf(',');
  final int colon = reason.indexOf(':');
  int cut = reason.length;
  if (comma >= 0) cut = comma;
  if (colon >= 0 && colon < cut) cut = colon;
  final String clause = reason.substring(0, cut).trim();
  // A clause that carries counts is not a sentence the dictionary can hold:
  // «6 of 6 beam lines have no designed depth» has one entry per building. The
  // counted form is recognised and answered with the clause that stands for
  // it, so the pill prints Arabic instead of the English it fell back to.
  if (RegExp(r'^\d+ of \d+ beam lines have no designed depth')
      .hasMatch(clause)) {
    return kBeamDepthClause;
  }
  return clause;
}

/// The clause the footings design writes when it has not run.
const String kFootingsClause = 'no footing has been designed';

/// The clause a tie-beam design that never ran writes.
const String kTieBeamClause = 'no tie-beam design has run for this project';

/// The clause a project with no pile cap writes.
const String kPileCapClause = 'the project has set no cap';

/// The clause a footing set writes when the refusal is the columns and not the
/// soil: the design named no input the reader can enter, so the pill falls back
/// to one fixed sentence instead of a clause of its own.
const String kColumnRefusalClause = 'the column design is refused';

/// The clause the beam-depth reason takes when it arrives with its counts in
/// it: one key for every building, instead of a sentence per count.
const String kBeamDepthClause = 'beam lines have no designed depth';

/// The cause the bill's biggest group of missing lines comes from, in the
/// reader's language, and how many lines it holds back.
class BillBlocker {
  const BillBlocker({required this.cause, required this.lines});

  /// A dictionary key, so the page prints it in the language it is read in.
  final String cause;

  /// How many lines of the bill wait on it.
  final int lines;
}

/// The one cause holding back the most lines of this bill, or null when the
/// bill has no line without a number, or when every missing line's reason is
/// one this file does not know.
///
/// [columnsDesigned] and [bearingEntered] only split the footings clause into
/// what the reader can actually do about it: the engine refuses a footing for
/// two different reasons and writes one sentence for both.
BillBlocker? biggestBlockerOf({
  required QuantityBoard? board,
  required bool columnsDesigned,
  required bool bearingEntered,
}) {
  if (board == null) return null;
  final Map<String, int> counts = <String, int>{};
  for (final QuantityLine line in board.notMeasured) {
    final String? reason = line.missing;
    if (reason == null || reason.trim().isEmpty) continue;
    final String clause = reasonClause(reason);
    counts[clause] = (counts[clause] ?? 0) + 1;
  }
  if (counts.isEmpty) return null;

  // The footings part itself carries the design's own refusal - the input it
  // waits for, named - while the lines that hang off it say their own
  // consequence. The cause of that group is the part's clause, not the words
  // the dependent lines use: the reader is told what to enter, and the count is
  // every line that waits on it.
  final String? footingsOwn = _footingsOwnClause(board);

  String? best;
  int bestCount = 0;
  // Ties go to the earlier family in the bill's own order, so the answer does
  // not move between two runs on the same project.
  for (final MapEntry<String, int> e in counts.entries) {
    if (e.value > bestCount) {
      best = e.key;
      bestCount = e.value;
    }
  }
  if (best == null) return null;

  final bool footingsGroup = best == kFootingsClause && footingsOwn != null;
  final String cause0 = footingsGroup ? footingsOwn : best;
  final String? cause = _causeKey(cause0, columnsDesigned, bearingEntered);
  if (cause == null) return null;
  // The footings part names the input and the lines under it say what they
  // cost: one cause, and the part is one of the lines it holds back. Counting
  // only the dependents would print six for the seven the page shows.
  return BillBlocker(
    cause: cause,
    lines: footingsGroup ? bestCount + 1 : bestCount,
  );
}

String? _causeKey(String clause, bool columnsDesigned, bool bearingEntered) {
  if (clause == kFootingsClause) {
    if (!columnsDesigned) return 'the columns are not designed';
    if (!bearingEntered) return 'the allowable bearing pressure is not entered';
    return 'the footings are not designed';
  }
  if (clause == kTieBeamClause) return 'the tie-beam design has not run';
  if (clause == kPileCapClause) return 'the project has no pile cap';
  // The design's own refusal, which names the input it waits for: the footing
  // line and every line that hangs off it carry that sentence now, so the pill
  // reads "the allowable bearing pressure is not entered" and counts all seven
  // lines it holds back, instead of counting six under "no footing has been
  // designed" - a cause nobody can enter into a field.
  if (clause == kColumnRefusalClause) return 'the footings are not designed';
  if (clause.isNotEmpty) return clause;
  return null;
}

/// The footings part's own clause: the design's refusal, cut at its first
/// colon, so it names one input. Null when there is no such part or it has a
/// number.
String? _footingsOwnClause(QuantityBoard board) {
  for (final QuantityLine line in board.notMeasured) {
    if (line.id != 'footings_rc') continue;
    final String? why = line.missing;
    if (why == null || why.trim().isEmpty) return null;
    final String clause = reasonClause(why);
    return clause == kFootingsClause ? null : clause;
  }
  return null;
}

/// How many lines of this bill wait on the footings design: the number the
/// footings page prints under the bearing pressure it is missing.
int footingBlockedLines(QuantityBoard? board) {
  if (board == null) return 0;
  // The clause is the footings' own, read off the footing line itself: when the
  // design refuses it names the input it waits for, and every line that hangs
  // off it carries that same clause. Reading it here keeps the count right
  // whether the reason is the design's sentence or the older "no footing has
  // been designed" - the number is the lines that wait on this one design, not
  // the words they use.
  final String clause = _footingsOwnClause(board) ?? kFootingsClause;
  int n = 0;
  for (final QuantityLine line in board.notMeasured) {
    final String? reason = line.missing;
    if (reason == null) continue;
    final String c = reasonClause(reason);
    // The footings part names the input; the lines that hang off it say their
    // own consequence under the older clause. Both wait on the same design.
    if (c == clause || c == kFootingsClause) n++;
  }
  return n;
}

/// Where a cause is fixed: the routed screen that owns the input it waits for.
///
/// A pill that names the cause and stops is a sentence that sends the engineer
/// looking. The mapping lives beside the causes themselves, so a cause that
/// gains a screen gains its door in the same file, and a cause with no screen
/// to fix it gets no door rather than a door to the wrong page.
class BillTarget {
  const BillTarget(this.navId, {required this.label});

  /// A routed nav id: [navIdRouted] answers true for it.
  final String navId;

  /// A dictionary key: the words that say where the tap goes.
  final String label;
}

BillTarget? billTargetOf(String cause) => switch (cause) {
      // The footings refuse on the columns: the ends are entered on the
      // columns page, and the case is what the column design refuses without.
      'the columns have no stated ends' ||
      'the columns are not designed' ||
      'the column design is refused' =>
        const BillTarget('columns', label: 'Set the column ends'),
      'the allowable bearing pressure is not entered' ||
      'the footings are not designed' =>
        const BillTarget('footings', label: 'Enter the bearing pressure'),
      'the tie-beam design has not run' =>
        const BillTarget('tie_beams', label: 'Open the tie beams'),
      'the project has no pile cap' =>
        const BillTarget('pile_cap', label: 'Open the pile cap'),
      kBeamDepthClause => const BillTarget('beams', label: 'Open the beams'),
      _ => null,
    };
