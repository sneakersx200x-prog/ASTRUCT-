/// The stair's notes: one line per check, each carrying the rule it rests on.
///
/// The stair engine already tags every number it produces - `StairCheck` holds
/// the rule in `source` ("the clause, or the word practice") and the tag that
/// says whether the clause was read at its printed page. A note sheet written
/// from those checks is a reading of the design, not a page of prose: every line
/// traces to the row that produced it, and a check whose rule was never recorded
/// is dropped rather than softened into a general note.
///
/// The count at the foot is measured from the checks that could have been
/// printed, not from the lines that survived: a sheet that says it is complete
/// when it is not is the same fault as a plate set that reports itself whole
/// with plates missing.
library;

import '../../engine/design/stair/stair_detailing.dart';

/// The note sheet's lines, and how many checks were dropped for having no rule.
class StairNotes {
  const StairNotes({
    required this.lines,
    required this.dropped,
    required this.total,
  });

  final List<String> lines;
  final int dropped;
  final int total;

  bool get complete => dropped == 0;
}

/// One line per check that carries a rule, then the count of what was dropped.
StairNotes stairNotesOf(List<StairCheck> checks) {
  final List<String> lines = <String>[];
  int dropped = 0;
  for (final StairCheck c in checks) {
    final String rule = c.source.trim();
    // A check with no rule recorded is not a note: printing it without its
    // clause would be a requirement nobody can look up.
    if (rule.isEmpty) {
      dropped++;
      continue;
    }
    final String tag = c.tag == StairTag.codeVerified
        ? 'CODE-VERIFIED'
        : 'ARITHMETIC ONLY';
    final String numbers = c.detail.trim().isEmpty
        ? ''
        : '${c.detail.trim()} ';
    lines.add('${c.name}: $numbers($rule) [$tag]');
  }
  lines.add('$dropped of ${checks.length} notes not printed');
  return StairNotes(lines: lines, dropped: dropped, total: checks.length);
}
