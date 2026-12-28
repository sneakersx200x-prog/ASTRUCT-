// What the printed cover tables say, asked as a question.
//
// The four covers used to be six manual numbers on a screen: slab, beam,
// column, footing, the fire period and a durability value typed off the page.
// The tables are in the tree now, so the covers are outputs, not inputs: the
// engineer enters the exposure class and the fire period, and these two
// functions read the page.
//
// A refusal is a value here. A dash in the fire table means the member is not
// permitted at that rating - a thicker cover does not buy it back - so the cell
// carries a reason instead of a number, and a caller that ignores the reason
// gets no number at all.
import 'cover_table_data.dart';

/// One answer from a table: a number with where it came from, or a refusal
/// with the reason in words.
class CoverFromTable {
  const CoverFromTable({
    this.mm,
    this.table = '',
    this.clause = '',
    this.printedPage = '',
    this.condition = '',
    this.refusal = '',
    this.clauseGoverning = '',
    this.governingPage = '',
  });

  /// The cover the table prints, in mm. Null when the table does not answer.
  final double? mm;
  final String table;
  final String clause;
  final String printedPage;
  final String condition;

  /// The clause that governs the requirement and the page it is printed on,
  /// when the reference carries them. Kept apart from [clause]/[printedPage],
  /// which are the table's own page: a citation that points at the table when
  /// the requirement is stated two pages earlier sends the reader elsewhere.
  final String clauseGoverning;
  final String governingPage;

  /// Why there is no number. Empty when [mm] is a number.
  final String refusal;

  bool get answered => mm != null;

  /// The clause that governs, and its page, when the reference carries them.
  /// The number printed on the table's own page is the fallback, and the two are
  /// kept apart: a citation that points at the table's page when the requirement
  /// is stated two pages earlier sends the reader to the wrong place.
  /// The line a sheet prints under the value: the number and where it was read.
  String get source {
    if (table.isEmpty) return refusal;
    final String governing = clauseGoverning.isEmpty
        ? (clause.isEmpty ? '' : ', cl $clause on p.$printedPage')
        : ', cl $clauseGoverning on p.$governingPage';
    return 'table $table$governing';
  }
}

/// The durability cover for an exposure class and a condition.
///
/// [exposure] is the class the engineer entered. An empty one is a refusal that
/// names it - never a default class, because a cover for the wrong exposure is
/// a cover for another building.
///
/// The printed tables have no member column: at one class and condition a slab,
/// a beam and a column take the same durability cover. The member only enters
/// the fire table, where the pages do split it.
CoverFromTable durabilityCoverFor({
  required String exposure,
  String? conditionId,
  bool prestressed = false,
}) {
  if (exposure.trim().isEmpty) {
    return const CoverFromTable(
      refusal: 'the exposure class is not entered, so no durability cover is read',
    );
  }
  final List<DurabilityCell> classRows = kDurabilityCells
      .where((DurabilityCell c) => c.exposure == exposure.trim())
      .toList();
  if (classRows.isEmpty) {
    return CoverFromTable(
      refusal: 'the exposure class "$exposure" is not in tables 2-21 to 2-23',
    );
  }
  final String? want = conditionId?.trim();
  if (want == null || want.isEmpty) {
    return CoverFromTable(
      refusal: 'the condition inside the exposure class is not chosen: '
          '${classRows.map((DurabilityCell c) => c.conditionId).join(', ')}',
    );
  }
  for (final DurabilityCell c in classRows) {
    if (c.conditionId == want) {
      return CoverFromTable(
        mm: prestressed ? c.prestressedMm : c.reinforcedMm,
        table: c.table,
        clause: c.clause,
        printedPage: c.printedPage,
        clauseGoverning: c.clauseGoverning,
        governingPage: c.governingPage,
        condition: c.conditionAr,
      );
    }
  }
  return CoverFromTable(
    refusal: 'the condition "$want" is not a row of the ${exposure.trim()} table',
  );
}

/// Every condition the class prints, so a screen can offer the rows the page
/// has instead of a text field that accepts anything.
List<DurabilityCell> durabilityConditionsFor(String exposure) => kDurabilityCells
    .where((DurabilityCell c) => c.exposure == exposure.trim())
    .toList();

/// The fire cover for a member at a period.
///
/// [condition] is the table row's own condition text: the beam table splits on
/// continuity, aggregate and the width band, and the row is chosen from what the
/// page prints rather than guessed from the width. When it is absent, every row
/// that matches the member and the period is returned by [fireRowsFor] and the
/// caller must choose - this function will not choose for it.
CoverFromTable fireCoverFor({
  required String member,
  required double hours,
  String? condition,
}) {
  if (hours <= 0) {
    return const CoverFromTable(
      refusal: 'the fire period is not entered, so no fire cover is read',
    );
  }
  final List<FireCell> rows = fireRowsFor(member: member, hours: hours);
  if (rows.isEmpty) {
    return CoverFromTable(
      refusal: 'table ${member == 'slab' ? '2-25' : member == 'beam' ? '2-26' : '2-28'} '
          'prints no row for a $member at $hours h',
    );
  }
  if (condition != null && condition.trim().isNotEmpty) {
    final List<FireCell> match = rows
        .where((FireCell c) => c.condition == condition.trim())
        .toList();
    if (match.isEmpty) {
      return CoverFromTable(
        refusal: 'the condition "$condition" is not a row of the $member table at $hours h',
      );
    }
    return _fire(match.first);
  }
  if (rows.length > 1) {
    return CoverFromTable(
      refusal: 'the $member table prints ${rows.length} rows at $hours h and the '
          'condition is not chosen: ${rows.map((FireCell c) => c.condition).join(' | ')}',
    );
  }
  return _fire(rows.first);
}

CoverFromTable _fire(FireCell c) {
  final double? mm = c.mm;
  if (mm == null) {
    return CoverFromTable(
      table: c.table,
      printedPage: c.printedPage,
      condition: c.condition,
      refusal: 'the table prints a dash: this ${c.member} is not permitted at '
          '${c.hours} h, and a thicker cover does not buy the rating back',
    );
  }
  return CoverFromTable(
    mm: mm,
    table: c.table,
    printedPage: c.printedPage,
    condition: c.condition,
  );
}

/// The rows the member's table prints at one period, in the page's order.
List<FireCell> fireRowsFor({required String member, required double hours}) =>
    kFireCells
        .where((FireCell c) =>
            c.member == member.trim() && (c.hours - hours).abs() < 1e-9)
        .toList();
