/// A code table as the paper prints it: its columns, its rows, and one line
/// that says what it is for.
///
/// The register (`code_register.dart`) holds the address of a table and the
/// evidence for it, and that evidence is a page of notes. A page of notes is not
/// a table: the reader who opens "code tables" wants to see the cells, and the
/// notes belong under them, small.
///
/// Nothing here is written by hand. A table that is not in [codeTables] is a
/// table whose cells the app does not hold yet, and the card says so rather than
/// drawing a table nobody read.
library;

/// One column of a printed table.
class CodeTableColumn {
  const CodeTableColumn({required this.label, this.unit});

  /// The column's heading, as the paper prints it.
  final String label;

  /// The unit the column's numbers are in, or null when the column is not a
  /// number. Latin, like every unit on the page.
  final String? unit;
}

/// One table of the code, with the cells the register read.
class CodeTable {
  const CodeTable({
    required this.number,
    required this.printed,
    required this.page,
    required this.clause,
    required this.purpose,
    required this.columns,
    required this.rows,
    this.state,
    this.readOn,
    this.dpi,
  });

  /// The number the app cites, e.g. `2-21`.
  final String number;

  /// The number as the page prints it.
  final String printed;

  /// The printed page, digits only.
  final String page;

  /// The clause that carries the table.
  final String clause;

  /// One line: what this table settles. This is the only prose on the card's
  /// face.
  final String purpose;

  final List<CodeTableColumn> columns;

  /// The body, one list per row, each as long as [columns]. A cell the paper
  /// leaves empty is the empty string, never a zero.
  final List<List<String>> rows;

  /// The register's own word for the read, shown small under the table.
  final String? state;

  /// When the page was read, and at what resolution.
  final String? readOn;
  final int? dpi;

  bool get hasCells => columns.isNotEmpty && rows.isNotEmpty;
}

/// The tables the app holds cells for, keyed by the number it cites.
///
/// Empty until the reading is handed over in this shape. An entry added here is
/// a claim that every cell was read off the page, so the only correct way to add
/// one is to copy the reading, not to fill a gap.
const Map<String, CodeTable> codeTables = <String, CodeTable>{};
