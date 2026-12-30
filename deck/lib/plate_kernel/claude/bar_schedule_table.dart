// bar_schedule_table.dart
// Kernel types (Pt, Seg, Txt, HAlign, VAlign, Ids, LayerCatalog) are supplied
// by the host compilation unit.
import 'dart:math' as math;

import '../src/entity.dart';
import '../src/geom.dart';
import '../src/layer.dart';

/// One line of the bar schedule.
class BarRow {
  const BarRow({
    required this.mark,
    required this.diameterMm,
    required this.count,
    required this.cutLengthMm,
    required this.shape,
    required this.bends,
    required this.element,
    this.spacingMm,
    this.role,
    this.uncounted,
  });

  /// The bar's mark, as the engine writes it ('B1', 'S2-3').
  ///
  /// A number here would be a second numbering beside the engine's, and the
  /// same bar would have two names. The first time the two disagree, a plate
  /// points at a mark the schedule does not hold - which does not read as an
  /// error, it reads as a table missing a row.
  final String mark;
  final double diameterMm;
  final int count;
  final double cutLengthMm;
  final String shape;
  final int bends;
  final String element;
  final double? spacingMm;

  /// What the bar does: main, distribution, suspended, nosing. Null when
  /// nobody knows, which is not the same as a bar with no job - a blank cell
  /// reads as a claim, so a caller that does not know prints that it does not.
  final String? role;

  /// Why this row carries no number, when the engine could not count it.
  ///
  /// A row the design could not count is not a row the schedule may drop: the
  /// table printed without it says the building has fewer bars than it has,
  /// and nothing on the paper says which one went missing. It stays, with a
  /// dash where its count would be and the engine's own words beside it, and
  /// [count] is zero so no total counts it as a bar of no length.
  final String? uncounted;

  /// Whether this row is a bar with a number, or a row waiting on one.
  bool get isCounted => uncounted == null;
}

/// A framed bar schedule in real millimetres.
///
/// Named for what it is. The kernel has a general table too - a grid of
/// words, and cells that can hold a drawing - and two classes called
/// ScheduleTable in one library is a collision every file that wants both has
/// to work around, and forgets to.
///
/// The optional title band sits above the frame; both lie inside
/// [widthMm] by [heightMm]. The y axis points up, so the table grows towards

/// negative y from its top-left corner.
class BarScheduleTable {
  const BarScheduleTable({
    required this.rows,
    required this.title,
    this.rowHeightMm = 6,
    this.textHeightMm = 2.0,
    this.headerHeightMm = 7,
    this.paddingMm = 1.0,
    this.spacingColumn = true,
    this.elementColumn = true,
    this.showTotals = true,
    this.drawingColumnMm = 0,
    this.drawingHeader = 'SKETCH',
    this.drawingBoxMm,
    this.drawingOf,
  });

  final List<BarRow> rows;
  final String title;

  final double rowHeightMm;
  final double textHeightMm;
  final double headerHeightMm;
  final double paddingMm;
  final bool spacingColumn;
  final bool elementColumn;
  final bool showTotals;

  /// Width of the column that carries the bar's own shape, in millimetres.
  /// Zero means there is no such column and the table is what it was.
  final double drawingColumnMm;

  /// The word over the drawing column.
  final String drawingHeader;

  /// The box a drawing is built in: the caller's coordinates run from (0, 0)
  /// to (widthMm, heightMm) with y up, and the table fits that box inside the
  /// cell it is given. Null when no drawing is supplied.
  final ({double widthMm, double heightMm})? drawingBoxMm;

  /// The shape of one bar, in the box [drawingBoxMm] describes.
  ///
  /// The shape is not pinned to the paper: it belongs to the row, so it moves
  /// with the row when the table grows and when it is split over two sheets.
  /// A caller with no shape returns nothing, and the cell stays empty rather
  /// than printing a shape nobody drew.
  ///
  /// This is the property the column exists for, and it is the one a later
  /// change is most likely to break while every test still passes: a shape
  /// placed at a fixed point on the paper looks right on the sheet it was
  /// tuned on, and is wrong on every other. Any change here that leaves the
  /// shape in one place while the rows move is not a fix. The test that
  /// holds it is `test/plate_kernel/claude_schedule_test.dart`: it adds a row
  /// below the first and asserts the first row's shape has not moved and the
  /// second row's shape is exactly one row band lower.
  final List<Ent> Function(BarRow row)? drawingOf;

  /// Minimum clearance between a text box and a rule.
  static const double _gapMm = 0.4;

  /// Text box height, including descenders, as a multiple of text height.
  static const double _boxFactor = 1.6;

  static const double _titleScale = 1.25;


  /// Advance used for glyphs outside the width table (the widest entry).
  static const int _fallbackAdvance = 1015;

  static const int _oslashAdvance = 778;

  /// Helvetica advances per 1000 units for code points 32..126.
  static const List<int> _advances = <int>[
    278, 278, 355, 556, 556, 889, 667, 191, 333, 333, // 32..41
    389, 584, 278, 333, 278, 278, 556, 556, 556, 556, // 42..51
    556, 556, 556, 556, 556, 556, 278, 278, 584, 584, // 52..61
    584, 556, 1015, 667, 667, 722, 722, 667, 611, 778, // 62..71
    722, 278, 500, 667, 556, 833, 722, 778, 667, 778, // 72..81
    722, 667, 611, 722, 667, 944, 667, 667, 611, 278, // 82..91
    278, 278, 469, 556, 333, 556, 556, 500, 556, 556, // 92..101
    278, 556, 556, 222, 222, 500, 222, 833, 556, 556, // 102..111
    556, 556, 333, 500, 278, 556, 500, 722, 500, 500, // 112..121

    500, 334, 260, 334, 584, // 122..126
  ];

  /// Overall width: the sum of the measured columns, or the title if wider.
  double get widthMm =>
      _columnWidths(_columns()).fold(0.0, (sum, w) => sum + w) +
      drawingColumnMm;

  /// Overall height: title band, header band, one band per row, total band.
  ///
  /// A band is never shorter than its text box plus the clearance on both
  /// sides.
  double get heightMm =>
      _titleBandMm +
      _headerBandMm +
      rows.length * _rowBandMm +
      (showTotals ? _rowBandMm : 0.0);


  /// Total mass in kg: unrounded row masses are summed, then rounded to 0.1.
  double get totalMassKg {
    final sum = rows.fold(0.0, (total, row) => total + _massKg(row));
    return (sum * 10).roundToDouble() / 10;
  }

  /// Rules and words of the table, with its top-left corner at [at].
  List<Object> entities({required Pt at}) {
    final columns = _columns();
    final widths = _columnWidths(columns);
    if (drawingColumnMm > 0) widths.add(drawingColumnMm);

    final xs = <double>[at.x];
    for (final width in widths) {
      xs.add(xs.last + width);
    }


    final frameTop = at.y - _titleBandMm;
    final ys = <double>[frameTop, frameTop - _headerBandMm];
    final bandCount = rows.length + (showTotals ? 1 : 0);
    for (var i = 0; i < bandCount; i++) {
      ys.add(ys.last - _rowBandMm);
    }

    final out = <Object>[];

    void rule(Pt a, Pt b) {
      out.add(
        Seg(id: Ids.next('seg'), layer: LayerCatalog.outline, a: a, b: b),
      );
    }


    void word(
      String text,
      String layer,
      Pt position,
      double height,
      HAlign align,
    ) {
      if (text.isEmpty) return;
      out.add(
        Txt(
          id: Ids.next('txt'),
          layer: layer,
          text: text,
          at: position,
          heightMm: height,
          align: align,

          valign: VAlign.middle,
        ),
      );
    }

    void band(int index, List<String> cells) {
      final y = (ys[index] + ys[index + 1]) / 2;
      for (var c = 0; c < cells.length; c++) {
        // A column past the measured ones is the shape column: it prints its
        // heading and nothing else, and its cells are drawings.
        final right = c < columns.length && columns[c].right;
        word(
          cells[c],
          LayerCatalog.text,
          Pt(right ? xs[c + 1] - _padMm : xs[c] + _padMm, y),
          textHeightMm,
          right ? HAlign.right : HAlign.left,
        );

      }
    }

    word(
      _clean(title),
      LayerCatalog.title,
      Pt(at.x + _padMm, at.y - _titleBandMm / 2),
      textHeightMm * _titleScale,
      HAlign.left,
    );

    for (final y in ys) {
      rule(Pt(xs.first, y), Pt(xs.last, y));
    }
    for (final x in xs) {
      rule(Pt(x, ys.first), Pt(x, ys.last));

    }

    final bool sketches = drawingColumnMm > 0 && drawingOf != null;
    band(0, <String>[
      for (final column in columns) column.head,
      if (sketches) drawingHeader,
    ]);
    for (var i = 0; i < rows.length; i++) {
      band(i + 1, <String>[
        for (final column in columns) column.cell(rows[i]),
        if (sketches) '',
      ]);
    }
    if (showTotals) {
      band(rows.length + 1, <String>[
        for (final column in columns) column.total,
        if (sketches) '',
      ]);
    }
    // The shapes, each inside its own row's cell: the row it belongs to is the
    // only thing that decides where it goes.
    if (sketches) {
      final double cellX = xs[xs.length - 2];
      final ({double widthMm, double heightMm}) box =
          drawingBoxMm ?? (widthMm: drawingColumnMm, heightMm: _rowBandMm);
      for (var i = 0; i < rows.length; i++) {
        final List<Ent> shape = drawingOf!(rows[i]);
        if (shape.isEmpty) continue;
        final double cellW = drawingColumnMm;
        final double cellH = _rowBandMm;
        final double scale = math.min(
          cellW / (box.widthMm <= 0 ? cellW : box.widthMm),
          cellH / (box.heightMm <= 0 ? cellH : box.heightMm),
        );
        // The cell's bottom edge is the lower rule of the row's band.
        final double bottom = ys[i + 2];
        final double dx = cellX + (cellW - box.widthMm * scale) / 2;
        final double dy = bottom + (cellH - box.heightMm * scale) / 2;
        for (final Ent entity in shape) {
          final Ent? placed = _place(entity, Pt(dx, dy), scale);
          if (placed != null) out.add(placed);
        }
      }
    }

    return out;
  }

  /// One row's height on the paper, so a caller placing a shape in a row can
  /// size it without measuring the table.
  double get rowBandMm => _rowBandMm;

  double get _padMm => math.max(paddingMm, _gapMm);

  double get _rowBandMm =>

      math.max(rowHeightMm, textHeightMm * _boxFactor + 2 * _gapMm);

  double get _headerBandMm =>
      math.max(headerHeightMm, textHeightMm * _boxFactor + 2 * _gapMm);

  double get _titleBandMm => _clean(title).isEmpty
      ? 0.0
      : math.max(
          headerHeightMm,
          textHeightMm * _titleScale * _boxFactor + 2 * _gapMm,
        );

  List<_Column> _columns() => <_Column>[
        (
          head: 'MARK',
          right: true,

          total: showTotals ? 'TOTAL' : '',
          cell: (row) => '${row.mark}',
        ),
        (
          head: 'BAR',
          right: false,
          total: '',
          cell: (row) => row.isCounted ? '\u00D8${_number(row.diameterMm)}' : '-',
        ),
        (
          head: 'No.',
          right: true,
          total: '',
          cell: (row) => row.isCounted ? '${row.count}' : '-',
        ),
        if (spacingColumn)
          (
            head: 'SPACING',
            right: false,
            total: '',
            cell: (row) {

              final spacing = row.spacingMm;
              return !row.isCounted || spacing == null ? '-' : '@${_number(spacing)}';
            },
          ),
        (
          head: 'CUT LEN',
          right: false,
          total: '',
          cell: (row) =>
              row.isCounted ? row.cutLengthMm.toStringAsFixed(0) : '-',
        ),
        (
          head: 'SHAPE',
          right: false,
          total: '',
          cell: (row) => row.isCounted ? _clean(row.shape) : '-',
        ),

        (head: 'BENDS', right: true, total: '', cell: (row) => row.isCounted ? '${row.bends}' : '-'),
        (
          head: 'MASS kg',
          right: true,
          total: totalMassKg.toStringAsFixed(1),
          cell: (row) => row.isCounted ? _massKg(row).toStringAsFixed(1) : '-',
        ),
        if (elementColumn)
          (
            head: 'ELEMENT',
            right: false,
            total: '',
            cell: (row) => _clean(row.element),
          ),
      ];


  /// Each column fits its widest cell; a wider title stretches the last one.
  List<double> _columnWidths(List<_Column> columns) {
    final widths = <double>[];
    for (final column in columns) {
      var widest = _textWidth(column.head, textHeightMm);
      for (final row in rows) {
        widest = math.max(widest, _textWidth(column.cell(row), textHeightMm));
      }
      if (showTotals) {
        widest = math.max(widest, _textWidth(column.total, textHeightMm));
      }
      widths.add(widest + 2 * _padMm);
    }

    final heading = _clean(title);
    if (heading.isNotEmpty) {

      final needed =
          _textWidth(heading, textHeightMm * _titleScale) + 2 * _padMm;
      final current = widths.fold(0.0, (sum, w) => sum + w);
      if (needed > current) widths.last += needed - current;
    }
    return widths;
  }

  /// One entity moved and scaled into a cell. The kinds a bar shape is built
  /// from are handled; anything else is left out rather than drawn in the
  /// wrong place, and a caller that passes a dimension gets no dimension here.
  static Ent? _place(Ent entity, Pt origin, double s) => switch (entity) {
        Seg(:final a, :final b, :final layer) => Seg(
            id: Ids.next('sk'),
            layer: layer,
            a: Pt(origin.x + a.x * s, origin.y + a.y * s),
            b: Pt(origin.x + b.x * s, origin.y + b.y * s),
          ),
        Poly(:final points, :final closed, :final layer) => Poly(
            id: Ids.next('sk'),
            layer: layer,
            points: <Pt>[
              for (final p in points) Pt(origin.x + p.x * s, origin.y + p.y * s),
            ],
            closed: closed,
          ),
        CircleE(:final center, :final radiusMm, :final layer) => CircleE(
            id: Ids.next('sk'),
            layer: layer,
            center: Pt(origin.x + center.x * s, origin.y + center.y * s),
            radiusMm: radiusMm * s,
          ),
        Txt(:final text, :final at, :final heightMm, :final layer) => Txt(
            id: Ids.next('sk'),
            layer: layer,
            text: text,
            at: Pt(origin.x + at.x * s, origin.y + at.y * s),
            heightMm: heightMm * s,
          ),
        _ => null,
      };

  /// How wide a string prints at [heightMm], from the table's own advance
  /// widths.
  ///
  /// Public because the DXF guard measures text too, and it measured with a
  /// flat 0.7 per character: 183 complaints on one stair sheet, 170 of them a
  /// word the guard thought was narrow and the table knew was wide, and every
  /// escaped glyph (`\U+00D8` is one Ø) counted as eight characters. A guard
  /// that cries wolf is a guard everybody learns to ignore, which is worse than
  /// none. There is one measure of a word in this tree, and this is it.
  static double textWidthMm(String text, double heightMm) =>
      _textWidth(text, heightMm);

  static double _textWidth(String text, double heightMm) {
    var units = 0;
    for (final code in text.runes) {
      if (code >= 32 && code <= 126) {
        units += _advances[code - 32];
      } else if (code == 216) {
        units += _oslashAdvance;
      } else {

        units += _fallbackAdvance;
      }
    }
    return units * heightMm / 1000;
  }

  static double _massKg(BarRow row) =>
      row.count *
      row.cutLengthMm /
      1000 *
      row.diameterMm *
      row.diameterMm /
      162;

  static String _number(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)

      : value.toString();

  static String _clean(String text) =>
      text.replaceAll(RegExp(r'[\x00-\x1F\x7F]+'), ' ').trim();
}

typedef _Column = ({
  String head,
  bool right,
  String total,
  String Function(BarRow row) cell,
});
