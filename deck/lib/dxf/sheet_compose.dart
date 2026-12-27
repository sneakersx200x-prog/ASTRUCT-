import 'dart:math' as math;

import '../engine/input/tools/bar_schedule.dart';
import 'dxf_document.dart';
import 'sheet_frame.dart';

// Composing a plate: one element's drawing placed in the sheet's drawing area at
// a standard scale, its bar schedule laid into the sheet's column, its words at
// the sheet's own text height.
//
// It is the other half of [SheetFrame]. The frame draws everything around the
// drawing and knows nothing about what goes inside it; this file puts the
// drawing in and never draws the frame itself. Both sit on [DxfDocument] alone,
// so the whole plate can be composed here without waiting on the tree's
// assembler.
//
// Two rules are enforced rather than documented:
//
//  * a view is drawn at one of [SheetScale]'s standards, chosen as the first
//    that fits, never at the ratio the fit happened to produce;
//  * the scale in the title block is the scale the views are drawn at. A sheet
//    whose block says 1:50 and whose view is 1:37.4 is a sheet a man measures
//    off and builds wrong, so the disagreement is recorded in [problems] the
//    caller can refuse to publish.

/// One element's drawing waiting to be placed, and what the sheet calls it.
class _PendingView {
  _PendingView(this.drawing, this.label, this.scale);

  final DxfDocument drawing;

  /// What the drawing is, as the sheet prints it under the view: 'STAIR ST1',
  /// 'FOOTING F1'.
  final String label;

  /// The scale the caller insists on, or null to take the first standard scale
  /// that fits.
  final SheetScale? scale;
}

/// Builds one plate: the frame, the views inside it, the schedule beside it.
class SheetComposer {
  SheetComposer({
    required this.frame,
    this.textMm = 2.5,
    this.labelMm = 3.5,
  });

  final SheetFrame frame;

  /// The height every word on the plate prints at, mm. A view drawn at 1:100
  /// and a view drawn at 1:20 both print their words at this size, because a
  /// plate is read at one distance whatever its views are scaled to.
  final double textMm;

  /// The height of a view's label, mm.
  final double labelMm;

  /// The width a character takes at its own height. Used to wrap a line into
  /// the schedule column and to hold the wrapped line inside it, so the budget
  /// and the check are the same number: two different aspects would let a line
  /// be wrapped to a width it then overruns. 0.8 is wider than the fonts these
  /// files are opened in, on purpose.
  static const double textAspect = 0.8;

  final List<_PendingView> _views = [];
  final List<ElementSchedule> _schedules = [];
  final List<String> _problems = [];
  final List<String> _notes = [];

  /// The scale each view was actually drawn at, in placement order, so the
  /// title block can be held against the drawing and not against the wish.
  final List<({String label, SheetScale scale})> _placed = [];

  /// Everything the plate could not do as asked, in words. A caller publishes a
  /// plate with an empty list, or tells the man what is wrong with it: a sheet
  /// that quietly drops a view is worse than a sheet that refuses to be made.
  List<String> get problems => List.unmodifiable(_problems);

  /// What is true of the plate without stopping it: a view whose words print
  /// smaller than the plate's own text, a scale the caller had to take because
  /// the drawing did not fit finer. They are kept apart from [problems] because
  /// a plate that is not drawn is not a plate, and a plate drawn with small
  /// words is a plate a man can still build from - as long as he is told.
  List<String> get notes => List.unmodifiable(_notes);

  /// Places [drawing] in the drawing area. Views stack top to bottom in the
  /// order they are placed.
  void place(DxfDocument drawing, {required String label, SheetScale? scale}) =>
      _views.add(_PendingView(drawing, label, scale));

  /// Lays [schedule] into the schedule column, under the ones already there.
  void schedule(ElementSchedule schedule) => _schedules.add(schedule);

  /// The plate, drawn. The frame first, so nothing the views or the schedule
  /// draw is hidden under a rule.
  DxfDocument build() {
    _problems.clear();
    _notes.clear();
    _placed.clear();
    final doc = DxfDocument(
      title: '${frame.number} ${frame.title}',
      paperWidthMm: frame.widthMm,
      paperHeightMm: frame.heightMm,
      // The plate is drawn in paper millimetres: the paper is the model space,
      // so its viewport is 1:1 and each view carries its own scale in its label.
      plotScale: 1,
    );
    frame.draw(doc);
    _placeViews(doc);
    _drawSchedules(doc);
    _checkStatedScale();
    return doc;
  }

  void _placeViews(DxfDocument doc) {
    if (_views.isEmpty) return;
    final a = frame.drawingArea;
    const gapMm = 12.0;
    final slotH =
        ((a.top - a.bottom) - gapMm * (_views.length - 1)) / _views.length;
    var top = a.top;

    for (final v in _views) {
      final e = v.drawing.extent;
      final w = e.maxX - e.minX;
      final h = e.maxY - e.minY;
      final availW = a.right - a.left;
      final availH = slotH - labelMm - 8;

      if (w <= 0 || h <= 0) {
        _problems.add('${v.label}: the drawing has no geometry to place');
        top -= slotH + gapMm;
        continue;
      }
      if (availH <= 0) {
        _problems.add(
          '${v.label}: the sheet is too short for ${_views.length} view(s) and '
          'their labels',
        );
        top -= slotH + gapMm;
        continue;
      }

      final need = math.max(w / availW, h / availH);
      // The drawing's words are authored at the size its own scale prints them
      // at, and they are placed at that size or shrunk - never enlarged: an
      // enlarged word runs into the line the drawing spaced under it, and a
      // plate that re-lays out a drawing is a plate that invents one.
      final authored = _commonTextHeight(v.drawing);
      final scale = v.scale ?? _scaleFor(need, authored);
      if (scale == null) {
        _problems.add(
          '${v.label}: ${w.round()} x ${h.round()} mm does not fit the drawing '
          'area even at ${SheetScale.values.last.label}, so it is not drawn',
        );
        top -= slotH + gapMm;
        continue;
      }

      final s = 1 / scale.denominator;
      final placedW = w * s;
      final placedH = h * s;
      final left = a.left + (availW - placedW) / 2;
      final bottom = top - labelMm - 8 - placedH;

      // The element's words are the element's own size - authored for the scale
      // it was drawn at - so they are re-set to the plate's. Proportionally, not
      // by levelling them: a drawing authored with a 140 heading and a 65 note
      // keeps that ratio, and levelling the two to one height makes the note run
      // into the line above it. The most common height becomes [textMm]; every
      // other keeps its place in the hierarchy.
      final copy = DxfDocument();
      copy.addDrawing(v.drawing);
      if (authored > 0) {
        final k = textMm * scale.denominator / authored;
        if (k <= 1) {
          copy.scaleText(k);
        } else {
          final printed = authored / scale.denominator;
          _notes.add(
            '${v.label}: its words print at ${printed.toStringAsFixed(1)} mm at '
            '${scale.label}, below the plate\'s ${textMm.toStringAsFixed(1)} mm. '
            'They are not enlarged - that runs each line into the one under it - '
            'so the drawing\'s own text size is what has to change, or the view '
            'drawn at a finer scale.',
          );
        }
      }

      doc.addDrawing(
        copy,
        dx: left - e.minX * s,
        dy: bottom - e.minY * s,
        scale: s,
      );
      _placed.add((label: v.label, scale: scale));

      // The label under the view: what it is and what it is drawn at, read
      // before any number on it.
      doc.text(
        '${v.label}    SCALE ${scale.label}',
        x: left + placedW / 2,
        y: bottom - labelMm - 3,
        heightMm: labelMm,
        layer: _textLayer,
        align: DxfAlign.centre,
      );

      if (left < a.left - 0.01 ||
          left + placedW > a.right + 0.01 ||
          bottom < a.bottom - 0.01 ||
          bottom + placedH > a.top + 0.01) {
        _problems.add(
          '${v.label}: placed at ${left.round()},${bottom.round()} to '
          '${(left + placedW).round()},${(bottom + placedH).round()}, outside the '
          'drawing area ${a.left.round()},${a.bottom.round()} to '
          '${a.right.round()},${a.top.round()}',
        );
      }
      top -= slotH + gapMm;
    }
  }

  /// The first standard scale at least as coarse as [need].
  static SheetScale? _standardThatFits(double need) {
    for (final s in SheetScale.values) {
      if (s.denominator >= need) return s;
    }
    return null;
  }

  /// The scale a view is drawn at when the caller states none: the finest
  /// standard scale that still fits the drawing area and still prints the
  /// drawing's words at the plate's size. Finest, because the plate has room
  /// and a drawing that fills it is a drawing a man can measure from; capped by
  /// the words, because a 1:100 view of a detail written for 1:20 is a view
  /// whose notes are not read.
  SheetScale? _scaleFor(double need, double authored) {
    final cap = authored > 0 ? authored / textMm : double.infinity;
    for (final s in SheetScale.values) {
      if (s.denominator >= need && s.denominator <= cap) return s;
    }
    // Nothing satisfies both: the drawing does not fit at a scale its words
    // survive. The coarsest that fits is drawn, and the words are reported.
    return _standardThatFits(need);
  }

  /// The height most of a drawing's words are written at: the size the drawing
  /// was authored in, which the plate re-sets to its own.
  static double _commonTextHeight(DxfDocument d) {
    final counts = <double, int>{};
    for (final e in d.entities) {
      final h = switch (e) {
        DxfText(:final heightMm) => heightMm,
        DxfDimension(:final textHeightMm) => textHeightMm,
        _ => 0.0,
      };
      if (h <= 0) continue;
      counts[h] = (counts[h] ?? 0) + 1;
    }
    if (counts.isEmpty) return 0;
    var best = 0.0;
    var bestCount = -1;
    for (final en in counts.entries) {
      if (en.value > bestCount || (en.value == bestCount && en.key > best)) {
        bestCount = en.value;
        best = en.key;
      }
    }
    return best;
  }

  void _drawSchedules(DxfDocument doc) {
    if (_schedules.isEmpty) return;
    final a = frame.scheduleArea;
    final left = a.left + 3;
    final widthMm = a.right - 3 - left;
    var y = a.top - 14;
    final bottomLimit = a.bottom + 4;

    for (final s in _schedules) {
      if (y - 20 < bottomLimit) {
        _problems.add(
          '${s.code}: the schedule column has no room left for it; the sheet '
          'needs another column or a second sheet',
        );
        return;
      }
      doc.text(
        '${s.code} - ${s.kind}',
        x: left,
        y: y,
        heightMm: 3.6,
        layer: _textLayer,
      );
      y -= 5.5;
      // What the rows are counted per, wrapped to the column: a basis sentence
      // is written for a man, not measured for a 64 mm column, and an unwrapped
      // one runs out over the drawing.
      y = _wrapped(doc, s.basis, left, y, 2.2, widthMm);
      y -= 4;

      // The header, at the x of each column's own numbers, so a number is read
      // under its own word.
      doc.text('MARK', x: left, y: y, heightMm: 2.2, layer: _textLayer);
      doc.text('BAR', x: left + _colBar, y: y, heightMm: 2.2, layer: _textLayer);
      doc.text('CUT', x: left + _colCut, y: y, heightMm: 2.2, layer: _textLayer);
      doc.text('No.', x: left + _colNo, y: y, heightMm: 2.2, layer: _textLayer);
      // The rule under the header, clear of the words above it: a rule through
      // a header's descenders is a header nobody reads.
      y -= 3.0;
      doc.line(left, y, a.right - 3, y, layer: _textLayer);
      y -= 4.5;

      for (final r in s.rows) {
        if (y - 14 < bottomLimit) {
          _problems.add(
            '${s.code}: ${s.rows.length} rows do not fit the schedule column; '
            'the sheet would print a table short of its own steel',
          );
          return;
        }
        y -= 4.2;
        doc.text(r.mark, x: left, y: y, heightMm: 2.4, layer: _textLayer);
        doc.text(
          r.counted ? r.barLabel : 'not counted',
          x: left + _colBar,
          y: y,
          heightMm: 2.4,
          layer: _textLayer,
        );
        doc.text(
          r.counted ? r.cutMm.toStringAsFixed(0) : '-',
          x: left + _colCut,
          y: y,
          heightMm: 2.4,
          layer: _textLayer,
        );
        doc.text(
          r.counted ? '${r.count}' : '-',
          x: left + _colNo,
          y: y,
          heightMm: 2.4,
          layer: _textLayer,
        );
        // Where the bar sits, under its own mark: a row read off the table is
        // placed on the drawing by this line, not by the mark alone.
        final under = r.counted ? r.role : r.cannotCount;
        y -= 3.4;
        y = _wrapped(doc, under, left, y, 1.9, widthMm);
        y -= 0.8;
      }

      y = _wrapped(
        doc,
        'steel ${s.totalKg.toStringAsFixed(1)} kg',
        left,
        y,
        2.2,
        widthMm,
      );
      y -= 8;
    }
  }

  /// Draws [s] wrapped to [widthMm] at [heightMm], and returns the y of the next
  /// free line under it. The character budget is the width over the width a
  /// character takes at that height, so a line that fits the column is a line
  /// that stays inside it.
  double _wrapped(
    DxfDocument doc,
    String s,
    double x,
    double y,
    double heightMm,
    double widthMm,
  ) {
    final chars = (widthMm / (heightMm * textAspect)).floor().clamp(8, 200);
    for (final line in SheetFrame.wrap(s, chars)) {
      doc.text(line, x: x, y: y, heightMm: heightMm, layer: _textLayer);
      y -= heightMm * 1.6;
    }
    return y;
  }

  /// A view drawn at a scale the title block does not state is a plate that
  /// lies about its own scale. Only 'as noted' may cover views of two scales.
  void _checkStatedScale() {
    final stated = frame.scale.trim();
    if (stated.isEmpty) {
      _problems.add('the title block states no scale');
      return;
    }
    if (stated.toLowerCase() == 'as noted') return;
    for (final p in _placed) {
      if (p.scale.label != stated) {
        _problems.add(
          '${p.label} is drawn at ${p.scale.label} but the title block states '
          '$stated',
        );
      }
    }
  }

  static const double _colBar = 17;
  static const double _colCut = 34;
  static const double _colNo = 48;

  static const String _textLayer = SheetFrame.textLayer;
}
