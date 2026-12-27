import 'dart:math' as math;

import '../report/identity.dart';
import 'dxf_document.dart';

// The sheet a drawing is presented on: the paper, the frame, the title block,
// the notes at the foot, the scale cell and the column the bar schedule sits in.
//
// It is a unit of its own, drawn on DxfDocument and nothing else, so it can be
// composed under whatever assembler this tree settles on: the assembler places
// views in [drawingArea], and this file draws everything around them. It carries
// no element geometry and no numbers of its own beyond the paper and the block
// layout.
//
// The sheet is drawn in model units, not in paper millimetres: one paper
// millimetre is [unitsPerMm] units, and [unitsPerMm] is the scale the plate is
// plotted at. A plate drawn in paper millimetres is a plate whose dimensions
// measure the paper: a 3000 mm flight came out 60 units long with "3000" written
// over it, so the number on the sheet and the number AutoCAD measures were two
// different numbers, and the sheet was the one that was wrong. At 1:50 the same
// flight is 3000 units with 3000 written on it, and the layout prints it at 1:50
// because that is what the viewport is set to.
//
// One language per line, Latin: a DXF text entity is one run, and the Arabic
// half of a plate is the assembler's to shape. Every field here is a value the
// caller hands in; a field the caller has no value for prints as a named gap,
// never as a blank a reader fills in himself.

/// The papers a set is printed on, in millimetres. A set is folded, filed and
/// printed at one size, so the paper is chosen once for the set and every sheet
/// follows it.
enum SheetPaper {
  a4(210, 297),
  a3(420, 297),
  a2(594, 420),
  a1(841, 594),

  /// The same papers stood on end. A tall drawing - a wall elevation with its
  /// notes under it, a stair with two sections - fills a portrait sheet and
  /// wastes half of a landscape one: measured on this set, the wall filled 33%
  /// of an A3 across and 94% down, and 68% of an A2 across when it was stood up.
  a3Portrait(297, 420),
  a2Portrait(420, 594),
  a1Portrait(594, 841);

  const SheetPaper(this.widthMm, this.heightMm);

  final double widthMm;
  final double heightMm;

  /// The frame's inset from the paper's edge, mm. Ten at the edge is the margin
  /// a printer can hold and a filer can punch; the drawing area starts inside
  /// it, and nothing is placed on the margin.
  static const double marginMm = 10;
}

/// The scales a shop drawing is plotted at. A detail that does not fit one of
/// these is drawn at the next one down, never at the number the fit produced: a
/// sheet at 1:37.4 is a sheet nobody can measure off.
enum SheetScale {
  s1to1(1, '1:1'),
  s1to2(2, '1:2'),
  s1to5(5, '1:5'),
  s1to10(10, '1:10'),
  s1to20(20, '1:20'),
  s1to25(25, '1:25'),
  s1to50(50, '1:50'),
  s1to100(100, '1:100'),
  s1to200(200, '1:200');

  const SheetScale(this.denominator, this.label);

  final double denominator;
  final String label;

  /// The smallest standard scale that fits [mmOnPaper] into [mmAvailable].
  /// Returns null when even the largest denominator is too big, so the caller
  /// says the view does not fit rather than shrinking it to nothing.
  static SheetScale? fit(double mmOnPaper, double mmAvailable) {
    if (mmOnPaper <= 0 || mmAvailable <= 0) return null;
    final need = mmOnPaper / mmAvailable;
    for (final s in values) {
      if (s.denominator >= need) return s;
    }
    return null;
  }
}

/// One line of the title block: the label and the value, or the gap.
class SheetField {
  const SheetField(this.label, this.value);
  final String label;

  /// Null is a value the caller does not hold. It prints as the label and
  /// "not stated", because a blank cell on a drawing is a cell somebody fills
  /// in by guess.
  final String? value;

  String get line => '$label: ${value ?? 'not stated'}';
}

/// The sheet around the drawing.
class SheetFrame {
  const SheetFrame({
    required this.paper,
    required this.title,
    required this.number,
    required this.scale,
    this.project,
    this.revision = 'A',
    this.date,
    this.level,
    this.notes = const [],
    this.scheduleColumnMm = 70,
    this.unitsPerMm = 1,
  });

  final SheetPaper paper;

  /// What the sheet is: FOUNDATION PLAN, COLUMN DETAILS, and so on.
  final String title;

  /// The sheet's number in the set: S-02.
  final String number;

  /// The scale the views are plotted at, as the drawing states it.
  final String scale;

  final String? project;
  final String revision;
  final DateTime? date;

  /// The level the drawing sits at, from the project's survey. Null when the
  /// project has not given one.
  final String? level;

  /// The notes at the foot of the sheet, one per line, already written.
  final List<String> notes;

  /// The column the bar schedule is laid into, mm, along the right edge. The
  /// caller fills it; this file only reserves it, because a schedule laid over a
  /// drawing is two documents on one page.
  final double scheduleColumnMm;

  /// Model units in one paper millimetre: the plate's plot scale. 1 draws the
  /// sheet in paper millimetres, which is only right for a sheet nothing is
  /// measured off; 50 draws an A3 as 21000 x 14850 units, so the drawing inside
  /// it is 1:1 and its dimensions measure what they print.
  final double unitsPerMm;

  /// The same sheet with another stated scale. A plate with one view has one
  /// scale, and the block has to state the one the view is drawn at: the caller
  /// asks the composer which scale that is and stamps it here before drawing.
  SheetFrame copyWith({String? scale, double? unitsPerMm}) => SheetFrame(
    paper: paper,
    title: title,
    number: number,
    scale: scale ?? this.scale,
    project: project,
    revision: revision,
    date: date,
    level: level,
    notes: notes,
    scheduleColumnMm: scheduleColumnMm,
    unitsPerMm: unitsPerMm ?? this.unitsPerMm,
  );

  /// The paper's width and height in model units.
  double get widthUnits => paper.widthMm * unitsPerMm;
  double get heightUnits => paper.heightMm * unitsPerMm;

  double get widthMm => paper.widthMm;
  double get heightMm => paper.heightMm;

  /// Paper millimetres to model units.
  double u(double mm) => mm * unitsPerMm;

  double get _m => u(SheetPaper.marginMm);

  /// The rectangle the views go in, in model units: inside the frame, above the
  /// notes and the title block, and left of the schedule column.
  ({double left, double bottom, double right, double top}) get drawingArea {
    final blockTop = _m + u(_titleBlockHeightMm) + notesHeightMm;
    return (
      left: _m,
      bottom: blockTop,
      right: widthUnits - _m - u(scheduleColumnMm),
      top: heightUnits - _m,
    );
  }

  /// The column the bar schedule is laid into, in model units.
  ({double left, double bottom, double right, double top}) get scheduleArea {
    return (
      left: widthUnits - _m - u(scheduleColumnMm),
      bottom: _m,
      right: widthUnits - _m,
      top: heightUnits - _m,
    );
  }

  static const double _titleBlockHeightMm = 70;
  static const double _noteLineMm = 6.4;

  /// How tall the notes at the foot are, in model units, measured from the lines
  /// they actually wrap to.
  ///
  /// It is measured rather than fixed because the drawing area starts above it:
  /// a band assumed to be no height puts a view's last dimension on top of note
  /// 3. The lines are the same ones [_notes] draws, from the same wrap.
  double get notesHeightMm {
    if (notes.isEmpty) return 0;
    final lines = _noteLines();
    return u(10 + lines.length * _noteLineMm + 4);
  }

  /// Draws the paper, the frame, the title block, the notes and the scale cell.
  /// Nothing is drawn outside the paper.
  void draw(DxfDocument doc) {
    final w = widthUnits, h = heightUnits;

    doc.layer(frameLayer, kDxfBlack, lineWeightMm: 0.50);
    doc.layer(textLayer, kDxfBlack, lineWeightMm: 0.25);

    // The paper's edge, and the frame inside it. Two lines, because a sheet is
    // trimmed to the outer one and read to the inner one.
    doc.rect(0, 0, w, h, layer: frameLayer);
    doc.rect(_m, _m, w - _m, h - _m, layer: frameLayer);

    _titleBlock(doc);
    _notes(doc);
    _scheduleColumn(doc);
  }

  void _titleBlock(DxfDocument doc) {
    final blockW = math.min(u(190), widthUnits - 2 * _m - u(scheduleColumnMm));
    final left = _m;
    final bottom = _m;
    final top = bottom + u(_titleBlockHeightMm);

    doc.rect(left, bottom, blockW, u(_titleBlockHeightMm), layer: frameLayer);

    // The title in a band across the top of the block: what a man reads from
    // across the table before he reads anything else.
    final titleRule = top - u(16);
    doc.line(left, titleRule, left + blockW, titleRule, layer: frameLayer);
    doc.text(
      title,
      x: left + u(3),
      y: titleRule + u(5),
      heightMm: u(6),
      layer: textLayer,
    );

    // Four rows under it, and a bar at the foot for the maker and the code.
    // The rules are drawn first and every value is placed inside a cell of
    // them: a value that lands on a rule is a value nobody reads, which is what
    // the block did when the rows and the cell lines were counted separately.
    final rowsTop = titleRule;
    final rowsBottom = bottom + u(8);
    final rowH = (rowsTop - rowsBottom) / 4;
    for (var i = 1; i < 4; i++) {
      final y = rowsTop - rowH * i;
      doc.line(left, y, left + blockW, y, layer: frameLayer);
    }
    final mid = left + blockW / 2;
    // The divider only between the rows that carry two values: the project and
    // the level are one long value each.
    doc.line(mid, rowsTop - rowH * 2, mid, rowsBottom, layer: frameLayer);

    void value(String s, double x, double rowTop, {double sizeMm = 3.6}) =>
        doc.text(
          s,
          x: x,
          y: rowTop - u(7.5),
          heightMm: u(sizeMm),
          layer: textLayer,
        );

    // The rows are counted from the title rule down: row one starts at the
    // rule, and the fourth row's top is three rows under it. Counting the fourth
    // from four rows down put it on the block's own bottom edge, where it read
    // as part of the maker's bar.
    value(SheetField('Project', project).line, left + u(3), rowsTop);
    value(SheetField('Level', level).line, left + u(3), rowsTop - rowH);
    value('Sheet $number', left + u(3), rowsTop - rowH * 2);
    value('Scale $scale', mid + u(3), rowsTop - rowH * 2);
    value('Rev $revision', left + u(3), rowsTop - rowH * 3);
    value(_dateLine(), mid + u(3), rowsTop - rowH * 3);

    // The bar at the foot: what made the sheet and to what code.
    doc.line(left, rowsBottom, left + blockW, rowsBottom, layer: frameLayer);
    doc.text(
      '$kAppName   ECP 203-2025',
      x: left + u(3),
      y: bottom + u(2.4),
      heightMm: u(3.0),
      layer: textLayer,
    );
  }

  String _dateLine() {
    final d = date;
    if (d == null) return 'Date not stated';
    final y = d.year.toString().padLeft(4, '0');
    final mo = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return 'Date $y-$mo-$day';
  }

  /// The notes as the sheet prints them: numbered, wrapped on words, one run
  /// per line. Public so the composer can measure what it is placing above.
  List<String> _noteLines() {
    final maxChars =
        ((widthMm - 2 * SheetPaper.marginMm - scheduleColumnMm) / (3.2 * 0.7))
            .floor();
    return [
      for (var i = 0; i < notes.length; i++)
        ...wrap('${i + 1}. ${notes[i]}', maxChars),
    ];
  }

  void _notes(DxfDocument doc) {
    if (notes.isEmpty) return;
    final left = _m + u(4);
    final top = _m + u(_titleBlockHeightMm) + notesHeightMm;
    doc.text('NOTES', x: left, y: top - u(4), heightMm: u(4), layer: textLayer);
    var at = top - u(4) - u(_noteLineMm) - u(1);
    for (final line in _noteLines()) {
      doc.text(line, x: left, y: at, heightMm: u(3.2), layer: textLayer);
      at -= u(_noteLineMm);
    }
  }

  void _scheduleColumn(DxfDocument doc) {
    final a = scheduleArea;
    doc.line(a.left, a.bottom, a.left, a.top, layer: frameLayer);
    doc.text(
      'BAR SCHEDULE',
      x: a.left + u(3),
      y: a.top - u(8),
      heightMm: u(4),
      layer: textLayer,
    );
  }

  /// Wraps on words, never mid-word, and never returns a line longer than
  /// [maxChars]: a note that runs off the sheet is a note nobody reads to the
  /// end.
  static List<String> wrap(String s, int maxChars) {
    final words = s.split(' ');
    final out = <String>[];
    var line = '';
    for (final w in words) {
      final next = line.isEmpty ? w : '$line $w';
      if (next.length > maxChars && line.isNotEmpty) {
        out.add(line);
        line = w;
      } else {
        line = next;
      }
    }
    if (line.isNotEmpty) out.add(line);
    return out;
  }

  // The sheet's own two layers, named apart from any element's: an element
  // drawing writes its notes on 'text' too, and two documents on one page that
  // share a layer name cannot be turned off one at a time. A man who wants the
  // schedule gone turns off 'sheetText'; one who wants the drawing gone turns
  // off its own layers and keeps the sheet.
  static const String frameLayer = 'sheet';
  static const String textLayer = 'sheetText';
}
