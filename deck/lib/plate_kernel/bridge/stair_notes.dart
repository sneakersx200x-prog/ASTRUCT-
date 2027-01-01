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

/// One note, split into what a reader acts on and where it came from.
///
/// The sheet printed the two joined in one sentence - "Riser, maximum: 163 mm
/// not more than 170 mm (Executive regulations ... art. 104 (two matching
/// published copies, not the Official Gazette) ...)" - so a bracket opened
/// inside a sentence that was already in a bracket, and 25 of 25 notes carried
/// their citation in the middle of the rule. The rule and the reference are two
/// things, and the plate prints them in two places.
class StairNote {
  const StairNote({
    required this.name,
    required this.detail,
    required this.source,
    required this.tag,
  });

  /// What the check is: "Riser, maximum".
  final String name;

  /// The comparison in numbers: "163 mm not more than 170 mm".
  final String detail;

  /// The rule behind it, as the check recorded it - the clause, or the word
  /// practice. Printed in the reference column, never inside the rule.
  final String source;

  /// CODE-VERIFIED or ARITHMETIC ONLY, printed in the status column.
  final String tag;

  /// The rule as a sentence, with no citation in it.
  String get text => detail.isEmpty ? name : '$name: $detail';
}

/// The note sheet's lines, and how many checks were dropped for having no rule.
class StairNotes {
  const StairNotes({
    required this.lines,
    required this.rows,
    required this.dropped,
    required this.total,
  });

  /// The rule sentences, one per note: the note column of the sheet.
  final List<String> lines;

  /// The same notes with their reference and status kept apart.
  final List<StairNote> rows;
  final int dropped;
  final int total;

  bool get complete => dropped == 0;
}

/// A citation a check's detail carries inside its own sentence: a clause
/// number, the code's name, an article or a page, in brackets.
final RegExp _citationInDetail =
    RegExp(r'\(([^)]*(?:\d+-\d|ECP|\bart\.|PDF|p\.\d)[^)]*)\)');

/// One line per check that carries a rule, then the count of what was dropped.
StairNotes stairNotesOf(List<StairCheck> checks) {
  final List<String> lines = <String>[];
  final List<StairNote> rows = <StairNote>[];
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
    // A check's detail sometimes carries its citation inside the sentence - a
    // clause number in brackets after the comparison. Printed as it comes, that
    // is a bracket in a rule, and the notes sheet refuses it by name: the rule
    // and the reference are two columns. The bracket moves to the reference and
    // the sentence keeps the comparison, so nothing is lost and nothing is
    // printed twice.
    String detail = c.detail.trim();
    String reference = rule;
    final RegExpMatch? cited = _citationInDetail.firstMatch(detail);
    if (cited != null) {
      final String found = cited.group(1)!.trim();
      detail = detail
          .replaceRange(cited.start, cited.end, '')
          .replaceAll(RegExp(r'\s{2,}'), ' ')
          .trim();
      if (found.isNotEmpty && !reference.contains(found)) {
        reference = reference.isEmpty ? found : '$reference · $found';
      }
    }
    final StairNote note = StairNote(
      name: c.name,
      detail: detail,
      source: reference,
      tag: tag,
    );
    rows.add(note);
    lines.add(note.text);
  }
  lines.add('$dropped of ${checks.length} notes not printed');
  return StairNotes(
    lines: lines,
    rows: rows,
    dropped: dropped,
    total: checks.length,
  );
}
