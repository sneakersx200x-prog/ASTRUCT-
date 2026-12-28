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
  return reason.substring(0, cut).trim();
}

/// The clause the footings design writes when it has not run.
const String kFootingsClause = 'no footing has been designed';

/// The clause a tie-beam design that never ran writes.
const String kTieBeamClause = 'no tie-beam design has run for this project';

/// The clause a project with no pile cap writes.
const String kPileCapClause = 'the project has set no cap';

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

  final String? cause = _causeKey(best, columnsDesigned, bearingEntered);
  if (cause == null) return null;
  return BillBlocker(cause: cause, lines: bestCount);
}

String? _causeKey(String clause, bool columnsDesigned, bool bearingEntered) {
  if (clause == kFootingsClause) {
    if (!columnsDesigned) return 'the columns are not designed';
    if (!bearingEntered) return 'the allowable bearing pressure is not entered';
    return 'the footings are not designed';
  }
  if (clause == kTieBeamClause) return 'the tie-beam design has not run';
  if (clause == kPileCapClause) return 'the project has no pile cap';
  return null;
}

/// How many lines of this bill wait on the footings design: the number the
/// footings page prints under the bearing pressure it is missing.
int footingBlockedLines(QuantityBoard? board) {
  if (board == null) return 0;
  int n = 0;
  for (final QuantityLine line in board.notMeasured) {
    final String? reason = line.missing;
    if (reason == null) continue;
    if (reasonClause(reason) == kFootingsClause) n++;
  }
  return n;
}
