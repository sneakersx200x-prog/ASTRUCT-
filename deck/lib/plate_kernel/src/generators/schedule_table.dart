/// A schedule as a drawing: a ruled table of rows, drawn in paper millimetres.
///
/// A column or a beam whose plate is one sheet per element is a set nobody
/// prints; the same elements as rows of a table are one sheet, and the reader
/// finds `C7` by looking down a column instead of turning pages.
library;

import '../emit.dart' show Prim, PrimKind;
import '../entity.dart';
import '../geom.dart';
import '../layer.dart';
import '../plate_view.dart';

/// One column of a schedule: its heading and how wide it prints.
class ScheduleColumn {
  const ScheduleColumn(this.heading, this.widthMm);

  final String heading;
  final double widthMm;
}

/// Builds a table view from headings and rows.
/// A drawing inside one cell of a table.
///
/// The shape is built in printed millimetres with its origin at the cell's
/// bottom-left corner and y up, and the table places it in the cell it belongs
/// to. It is not a picture pinned to the paper: the cell moves when the table
/// grows, when a row is inserted, or when the table is split over two sheets,
/// and the drawing goes with the cell it is in.
class ScheduleDrawing {
  const ScheduleDrawing({required this.prims});

  /// The drawing itself, in printed millimetres from the cell's own corner.
  final List<Prim> prims;
}

/// One cell of a table: words, or a drawing. A column that prints a bar shape
/// and a column that prints a number are the same kind of cell to the table,
/// and the table knows nothing about bars.
class ScheduleCell {
  const ScheduleCell.text(String this.text) : drawing = null;
  const ScheduleCell.of(this.drawing) : text = null;

  final String? text;
  final ScheduleDrawing? drawing;

  bool get isDrawing => drawing != null;
}

class ScheduleTable {
  const ScheduleTable({
    required this.title,
    required this.columns,
    required this.rows,
    this.scaleDenominator = 20,
    this.printedTextMm = 2.5,
    this.rowHeightMm = 7,
    this.elementRef,
    this.cells = const <(int, int), ScheduleCell>{},
    this.note = '',
  });

  /// One line under the table, for what the cells cannot say in a column: a
  /// star whose meaning is a sentence. Empty prints nothing.
  final String note;

  /// Cells that carry something other than the row's own words, keyed by
  /// (row, column). A cell named here replaces the text at that place.
  final Map<(int, int), ScheduleCell> cells;

  final String title;
  final List<ScheduleColumn> columns;
  final List<List<String>> rows;
  final double scaleDenominator;
  final double printedTextMm;
  final double rowHeightMm;
  final String? elementRef;

  double _model(double printedMm) => printedMm * scaleDenominator;

  double get widthMm => columns.fold<double>(0, (a, c) => a + c.widthMm);
  double get heightMm => rowHeightMm * (rows.length + 1);

  /// The table plus its note, for the layout that places it.
  double get heightWithNoteMm => heightMm + (note.isEmpty ? 0 : rowHeightMm * 0.7);

  PlateView view() {
    final ents = <Ent>[];
    final t = _model(printedTextMm);
    final h = _model(heightMm);
    final rowH = _model(rowHeightMm);

    // A column is at least as wide as the widest word it carries.
    //
    // The declared width was a wish, not a measurement: the sheet index's SCALE
    // column is 26 mm and the register's re-measured value for the beam plates
    // is "1:5, 1:10, 1:20, NOT TO SCALE", which prints 36 mm wide. The word ran
    // through the column rule into the next cell, and the plate was refused by
    // the self-check - correctly, because a word with a line through it is not
    // a word. Widening the column to hold its own words is the table's job: a
    // number the register may grow must not decide whether the cover prints.
    final List<double> colW = <double>[
      for (final ScheduleColumn c in columns) _model(c.widthMm),
    ];
    for (var i = 0; i < columns.length; i++) {
      var need = TextMetrics.widthMm(columns[i].heading, t);
      for (var r = 0; r < rows.length; r++) {
        if (i >= rows[r].length) continue;
        final ScheduleCell? cell = cells[(r, i)];
        if (cell != null && cell.isDrawing) continue;
        final double wordW = TextMetrics.widthMm(cell?.text ?? rows[r][i], t);
        if (wordW > need) need = wordW;
      }
      // The word starts 0.8 text heights inside the cell and must end a third
      // of one before the rule, so the padding travels with the word.
      final double wanted = need + t * (0.8 + 0.33);
      if (wanted > colW[i]) colW[i] = wanted;
    }
    final double w = colW.fold<double>(0, (double a, double b) => a + b);

    ents.add(Poly(
      id: Ids.next('sch'),
      layer: LayerCatalog.outline,
      points: <Pt>[const Pt(0, 0), Pt(w, 0), Pt(w, h), Pt(0, h)],
      closed: true,
    ));
    var x = 0.0;
    for (var i = 0; i < columns.length; i++) {
      x += colW[i];
      if (x >= w - 0.01) break;
      ents.add(Seg(
        id: Ids.next('sch'),
        layer: LayerCatalog.dims,
        a: Pt(x, 0),
        b: Pt(x, h),
      ));
    }
    for (var r = 0; r <= rows.length; r++) {
      ents.add(Seg(
        id: Ids.next('sch'),
        layer: r == rows.length ? LayerCatalog.outline : LayerCatalog.dims,
        a: Pt(0, h - rowH * r),
        b: Pt(w, h - rowH * r),
      ));
    }

    if (note.isNotEmpty) {
      ents.add(Txt(
        id: Ids.next('sch'),
        layer: LayerCatalog.text,
        text: note,
        at: Pt(0, -_model(rowHeightMm * 0.55)),
        heightMm: t,
      ));
    }

    var cx = 0.0;
    for (var i = 0; i < columns.length; i++) {
      ents.add(Txt(
        id: Ids.next('sch'),
        layer: LayerCatalog.text,
        text: columns[i].heading,
        at: Pt(cx + t * 0.8, h - rowH + rowH * 0.3),
        heightMm: t,
      ));
      cx += colW[i];
    }
    for (var r = 0; r < rows.length; r++) {
      var rx = 0.0;
      // The top row is the headings, so the first data row is the second one
      // down from the top edge.
      final rowY = h - rowH * (r + 2) + rowH * 0.3;
      for (var i = 0; i < columns.length && i < rows[r].length; i++) {
        final ScheduleCell? cell = cells[(r, i)];
        if (cell != null && cell.isDrawing) {
          // The shape sits in the cell's own frame, scaled with the table, so
          // a table drawn at 1:50 prints the shape half the size of the same
          // table at 1:25 - which is what a printed millimetre means.
          final double cellH = rowH;
          final double scale = _model(1);
          for (final Prim prim in cell.drawing!.prims) {
            ents.add(_ent(prim.scaled(scale).translated(
              Pt(rx + _model(0.6), h - rowH * (r + 2) + cellH * 0.15),
            )));
          }
        } else {
          ents.add(Txt(
            id: Ids.next('sch'),
            layer: LayerCatalog.text,
            text: cell?.text ?? rows[r][i],
            at: Pt(rx + t * 0.8, rowY),
            heightMm: t,
          ));
        }
        rx += colW[i];
      }
    }

    return PlateView(
      label: title,
      view: View(
        name: title,
        title: title,
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: elementRef,
      minScaleDenominator: 1,
      // A table is not a drawing at a scale, and it says so itself. Every
      // caller used to have to remember to wrap it with `notToScale: true`,
      // and the slab's own schedule never did: the table was offered to the
      // composer as a scaled drawing, had no maximum scale registered, and the
      // whole slab plate was refused by name.
      notToScale: true,
      layerSet: LayerCatalog.standard,
    );
  }
}

/// A primitive as a drawing entity, so a cell drawing is drawn by the same
/// emitter as the rest of the sheet rather than pasted onto it.
Ent _ent(Prim p) => switch (p.kind) {
      PrimKind.line => Poly(
          id: Ids.next('cell'),
          layer: p.layer,
          points: p.pts,
        ),
      PrimKind.fill => Poly(
          id: Ids.next('cell'),
          layer: p.layer,
          points: p.pts,
          closed: true,
        ),
      PrimKind.circle => CircleE(
          id: Ids.next('cell'),
          layer: p.layer,
          center: p.center ?? const Pt(0, 0),
          radiusMm: p.radiusMm,
        ),
      PrimKind.arc => Poly(
          id: Ids.next('cell'),
          layer: p.layer,
          points: p.pts,
        ),
      PrimKind.text => Txt(
          id: Ids.next('cell'),
          layer: p.layer,
          text: p.text ?? '',
          at: p.at ?? const Pt(0, 0),
          heightMm: p.heightMm,
          align: p.align,
          valign: p.valign,
        ),
    };

/// The heading row a column schedule prints, so a bender reads the same column
/// in the same place on every sheet.
const List<ScheduleColumn> columnScheduleHeadings = <ScheduleColumn>[
  ScheduleColumn('MARK', 14),
  ScheduleColumn('SIZE mm', 22),
  ScheduleColumn('BARS', 20),
  ScheduleColumn('TIES', 24),
  ScheduleColumn('COVER', 16),
];

/// The columns a beam schedule prints.
const List<ScheduleColumn> beamScheduleHeadings = <ScheduleColumn>[
  ScheduleColumn('MARK', 14),
  ScheduleColumn('SIZE mm', 22),
  ScheduleColumn('TOP', 22),
  ScheduleColumn('BOTTOM', 22),
  ScheduleColumn('STIRRUPS', 26),
];

/// Rounds a number the way a schedule prints it: whole millimetres, no tail.
String scheduleNumber(double v) => v.round().toString();
