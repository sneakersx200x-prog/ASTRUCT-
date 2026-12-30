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

import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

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

/// Where the cells are shipped, by the path they are read from.
///
/// The path is the repository's own, the file the readings were written into:
/// a copy under `assets/` would be the same file twice, and the second one is
/// the one that stops being updated.
class CodeTablePaths {
  const CodeTablePaths._();

  /// `docs/references/code-tables.json`: one object per table, with the cells
  /// the reading holds.
  static const String tables = 'docs/references/code-tables.json';
}

/// The tables the app holds cells for, keyed by the number it cites.
///
/// Empty until [loadCodeTables] has run. An entry added here by hand is a claim
/// that every cell was read off the page, so the only correct way to add one is
/// to copy the reading, not to fill a gap.
Map<String, CodeTable> codeTables = <String, CodeTable>{};

/// The cells, read out of the app's own bundle.
///
/// [bundle] is the caller's when a test hands one over; the app's is
/// [rootBundle]. A failure here is the asset not being in the build, and it is
/// thrown rather than swallowed: a page that printed "no tables" for a missing
/// file would be reporting a packaging mistake as the state of the code.
Future<Map<String, CodeTable>> loadCodeTables([AssetBundle? bundle]) async {
  final AssetBundle b = bundle ?? rootBundle;
  final Map<String, CodeTable> parsed =
      parseCodeTables(await b.loadString(CodeTablePaths.tables));
  codeTables = parsed;
  return parsed;
}

/// The cells, from the file's own text.
///
/// Two rules the card depends on. A cell the file leaves empty stays the empty
/// string and never becomes a zero: an empty cell is a place the paper leaves
/// blank, and a zero there is a number nobody read. And a table with no rows is
/// not a table with no columns - it is a table the app does not hold, and the
/// card says so instead of drawing a frame.
Map<String, CodeTable> parseCodeTables(String source) {
  final Object? decoded = jsonDecode(source);
  // The file is an object: its own schema and provenance first, then `tables`.
  final Object? list = decoded is Map<String, dynamic> ? decoded['tables'] : decoded;
  if (list is! List) {
    throw const FormatException(
        'code-tables.json: the file holds a list of tables under `tables`');
  }
  final Map<String, CodeTable> out = <String, CodeTable>{};
  for (final Object? entry in list) {
    if (entry is! Map<String, dynamic>) continue;
    final List<List<String>> rows = <List<String>>[
      for (final Object? row in (entry['rows'] as List<Object?>? ?? const <Object?>[]))
        if (row is List)
          <String>[for (final Object? cell in row) cell == null ? '' : '$cell'],
    ];
    final List<CodeTableColumn> columns = <CodeTableColumn>[
      for (final Object? c in (entry['columns'] as List<Object?>? ?? const <Object?>[]))
        if (c is Map)
          CodeTableColumn(
            label: '${c['label'] ?? ''}',
            // An empty unit is no unit: the column is not a number.
            unit: (c['unit'] == null || '${c['unit']}'.isEmpty)
                ? null
                : '${c['unit']}',
          ),
    ];
    final CodeTable table = CodeTable(
      number: '${entry['number'] ?? ''}',
      printed: '${entry['printed'] ?? entry['number'] ?? ''}',
      page: '${entry['page'] ?? ''}',
      clause: '${entry['clause'] ?? ''}',
      purpose: '${entry['purpose'] ?? ''}',
      columns: columns,
      rows: rows,
      state: entry['state'] == null ? null : '${entry['state']}',
      readOn: entry['readOn'] == null ? null : '${entry['readOn']}',
      dpi: entry['dpi'] is num ? (entry['dpi'] as num).toInt() : null,
    );
    if (table.number.isEmpty) continue;
    out[table.number] = table;
  }
  return out;
}
