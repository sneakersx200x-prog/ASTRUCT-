/// A schedule as a drawing: a ruled table of rows, drawn in paper millimetres.
///
/// A column or a beam whose plate is one sheet per element is a set nobody
/// prints; the same elements as rows of a table are one sheet, and the reader
/// finds `C7` by looking down a column instead of turning pages.
library;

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
class ScheduleTable {
  const ScheduleTable({
    required this.title,
    required this.columns,
    required this.rows,
    this.scaleDenominator = 20,
    this.printedTextMm = 2.5,
    this.rowHeightMm = 7,
    this.elementRef,
  });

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

  PlateView view() {
    final ents = <Ent>[];
    final t = _model(printedTextMm);
    final w = _model(widthMm);
    final h = _model(heightMm);
    final rowH = _model(rowHeightMm);

    ents.add(Poly(
      id: Ids.next('sch'),
      layer: LayerCatalog.outline,
      points: <Pt>[const Pt(0, 0), Pt(w, 0), Pt(w, h), Pt(0, h)],
      closed: true,
    ));
    var x = 0.0;
    for (final c in columns) {
      x += _model(c.widthMm);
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

    var cx = 0.0;
    for (final c in columns) {
      ents.add(Txt(
        id: Ids.next('sch'),
        layer: LayerCatalog.text,
        text: c.heading,
        at: Pt(cx + t * 0.8, h - rowH + rowH * 0.3),
        heightMm: t,
      ));
      cx += _model(c.widthMm);
    }
    for (var r = 0; r < rows.length; r++) {
      var rx = 0.0;
      // The top row is the headings, so the first data row is the second one
      // down from the top edge.
      final rowY = h - rowH * (r + 2) + rowH * 0.3;
      for (var i = 0; i < columns.length && i < rows[r].length; i++) {
        ents.add(Txt(
          id: Ids.next('sch'),
          layer: LayerCatalog.text,
          text: rows[r][i],
          at: Pt(rx + t * 0.8, rowY),
          heightMm: t,
        ));
        rx += _model(columns[i].widthMm);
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
      layerSet: LayerCatalog.standard,
    );
  }
}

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
