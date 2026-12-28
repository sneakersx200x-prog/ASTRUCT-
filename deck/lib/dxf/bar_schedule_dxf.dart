import 'dart:math' as math;

import '../engine/input/tools/bar_schedule.dart';
import '../l10n/l10n.dart' show translations;
import 'dxf_document.dart';
import 'sheet_frame.dart' show SheetLanguage;

// The general bar schedule: every bar the set fixes, one row each, in one table
// on one sheet.
//
// The rows are the element schedules the engine produces - a column group's
// main bars, links and splice - and nothing here invents one. A mark that is on
// a plate and not in this table is steel nobody cuts; a row here with no plate
// is steel for a place nobody can find. The two are held together by the marks.
//
// The table is drawn in one column and the plate's own scale rule decides
// whether it fits: a schedule is read, not measured, so its text is the smallest
// thing on the sheet and the ink floor is what sizes it.
class BarScheduleDxf {
  const BarScheduleDxf({
    required this.schedules,
    this.textMm = 60,
    this.title = 'BAR SCHEDULE',
    this.language = SheetLanguage.english,
  });

  /// The language the table's own labels print in. The cells stay as the
  /// schedule has them - a mark, a diameter, a count - because those are the
  /// numbers a man bends to, and a translated mark is a different bar.
  final SheetLanguage language;

  final List<ElementSchedule> schedules;

  /// The height of a row's text in model units. The plate rescales it; what it
  /// decides here is the table's proportions, not the printed size.
  final double textMm;

  final String title;

  /// How many columns of rows the table is laid in.
  ///
  /// A schedule is a wide sheet and a long list: one column of ninety-six rows
  /// on an A1 filled 12% of the width and 97% of the height, which is a strip,
  /// not a sheet. The rows are split into as many columns as make the table
  /// roughly as wide as it is tall.
  int get columns {
    final lines = _lineCount;
    if (lines == 0) return 1;
    final colW = layout().width;
    final h = lines * textMm * 2.0;
    var n = 1;
    while (n < 8 && (colW * n) / (h / n) < 1.4) {
      n++;
    }
    return n;
  }

  static const String _rule = 'table';
  static const String _text = 'text';

  /// The columns, left to right, and what each one is called.
  static const List<String> headers = [
    'MARK',
    'ROLE',
    'Ø',
    'CUT',
    'No.',
    'SHAPE',
  ];

  /// The same six labels in the plate's language. Ø and No. are symbols and
  /// stay as they are: a diameter is a diameter in both languages.
  ///
  /// The second column is the bar's role, not the storey: 'الدور' on a plan is a
  /// level, and a man reading it in a bar schedule looks for a floor that is not
  /// there. The storey is already in the mark - C4-G1 carries it.
  List<String> get _labels => language == SheetLanguage.arabic
      ? const ['العلامة', 'البند', 'Ø', 'الطول', 'العدد', 'الشكل']
      : headers;

  /// What a bar's role is called on the plate. The engine's word is the row's
  /// data, and a role is a description of a bar - a label - so it prints in the
  /// plate's language.
  ///
  /// A word this table does not carry is read from the app's dictionary before
  /// the English is used: 'links' was typed here and in lib/l10n, and two
  /// copies of one word are two answers. The table keeps only the words the
  /// dictionary does not have.
  static const Map<String, String> roleAr = {
    'main': 'رئيسي',
    'column splice': 'وصلة',
    'link bend': 'كانة ربط',
    'crossties': 'رباطات',
  };

  String _role(String role) =>
      language == SheetLanguage.arabic
          ? (roleAr[role] ?? translations[role] ?? role)
          : role;

  /// A row's cells, in the order of [headers].
  List<String> cellsOf(BarScheduleRow r) => [
        r.mark,
        _role(r.role),
        r.diameterMm.toStringAsFixed(0),
        r.cutMm.toStringAsFixed(0),
        '${r.count}',
        // The set's own letter for a shape, from the schedule's extension: a
        // second vocabulary for the same shapes is two names for one bar.
        r.shape.letter,
      ];

  /// The width of a text in model units, from its own characters: a column is
  /// as wide as the widest word in it, never a fixed pitch - a fixed pitch cut
  /// 'column splice' in half.
  /// The estimate is generous on purpose: a narrow one let 'column splice' run
  /// across the diameter beside it, and a column that is too wide costs paper
  /// while a column that is too narrow costs the row.
  static double widthOf(String s, double t) => s.length * t * 0.80;

  /// The x of each column's left edge, and the table's width.
  ({List<double> xs, double width}) layout() {
    final widths = List<double>.filled(headers.length, 0);
    final labels = _labels;
    for (var i = 0; i < labels.length; i++) {
      widths[i] = widthOf(labels[i], textMm);
    }
    for (final s in schedules) {
      for (final r in s.rows) {
        final cells = cellsOf(r);
        for (var i = 0; i < cells.length; i++) {
          widths[i] = math.max(widths[i], widthOf(cells[i], textMm));
        }
      }
    }
    final xs = <double>[];
    var x = 0.0;
    for (final w in widths) {
      xs.add(x);
      x += w + textMm * 1.6;
    }
    return (xs: xs, width: x);
  }

  /// Every line the table carries: an element's own line, then its rows.
  int get _lineCount {
    var n = 0;
    for (final s in schedules) {
      n += 1 + s.rows.length;
    }
    return n;
  }

  DxfDocument build({bool sheet = true}) {
    final doc = DxfDocument(title: title);
    doc.layer(_rule, kDxfBlack, lineWeightMm: 0.13);
    doc.layer(_text, kDxfBlack, lineWeightMm: 0.13);

    final t = textMm;
    final l = layout();
    final rowH = t * 2.0;
    final n = columns;
    // The lines, in reading order: an element's line, then its bars.
    final lines = <({String text, bool isElement, List<String>? cells})>[];
    for (final s in schedules) {
      // The code alone: the column beside it says what the bars are, and a
      // kind repeated in one language on an Arabic table is the only word on the
      // sheet that says what the group is.
      lines.add((text: s.code, isElement: true, cells: null));
      for (final r in s.rows) {
        lines.add((text: r.mark, isElement: false, cells: cellsOf(r)));
      }
    }
    final perColumn = (lines.length / n).ceil();

    for (var c = 0; c < n; c++) {
      final x0 = c * (l.width + t * 3);
      var y = 0.0;
      // Every column carries its own head: a column of numbers with the head on
      // the first column only is a column a man reads from memory.
      final labels = _labels;
      for (var i = 0; i < labels.length; i++) {
        doc.text(labels[i], x: x0 + l.xs[i], y: y, heightMm: t, layer: _text);
      }
      y -= rowH * 0.55;
      doc.line(x0, y, x0 + l.width, y, layer: _rule);
      y -= rowH * 0.75;

      final from = c * perColumn;
      final to = math.min(from + perColumn, lines.length);
      for (var i = from; i < to; i++) {
        final line = lines[i];
        if (line.isElement) {
          doc.text(line.text, x: x0, y: y, heightMm: t * 1.15, layer: _text);
        } else {
          final cells = line.cells!;
          for (var k = 0; k < cells.length; k++) {
            doc.text(cells[k], x: x0 + l.xs[k], y: y, heightMm: t, layer: _text);
          }
        }
        y -= rowH;
      }
      // A rule under the last row of the column: a table that ends in white
      // ends nowhere.
      doc.line(x0, y + rowH * 0.45, x0 + l.width, y + rowH * 0.45, layer: _rule);
    }
    return doc;
  }
}
