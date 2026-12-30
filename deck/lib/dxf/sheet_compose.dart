import '../engine/input/text/language.dart';
import '../engine/input/tools/bar_schedule.dart';
import '../painters/drawing_scale.dart';
import 'dxf_document.dart';
import 'sheet_fit.dart';
import 'sheet_fit.dart' as sheet_fit;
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
// The plate is drawn in the sheet's model units, where one paper millimetre is
// [SheetFrame.unitsPerMm] units, and the drawing is placed at 1:1 inside it. A
// plate drawn in paper millimetres measures the paper: a 3000 mm flight came out
// 60 units long with "3000" written over it, so the number on the sheet and the
// number a man measures in AutoCAD were two different numbers.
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
    this.textMm = 3.5,
    this.labelMm = 3.5,
    this.publishWithGaps = false,
  });

  /// Whether a plate may be published with rows that carry no number.
  ///
  /// A plate is not published with steel nobody can cut - but a plate that is
  /// missing from the set is worse than one that says, row by row, what it does
  /// not have. The rows print their own reason in the place their numbers would
  /// be, so the sheet states the gap where a man looks for the number; this flag
  /// lets that sheet be drawn and counted.
  final bool publishWithGaps;

  final SheetFrame frame;

  /// The height every word on the plate prints at, mm of paper. A view drawn at
  /// 1:100 and a view drawn at 1:20 both print their words at this size, because
  /// a plate is read at one distance whatever its views are scaled to.
  final double textMm;

  /// The height of a view's label, mm of paper.
  final double labelMm;

  /// The room a view's label takes under it, mm of paper: the mark, then the
  /// scale in the plate's language and the English under it. A label of two
  /// languages is three lines, and a block measured for one puts the last line
  /// on the notes band - Main's rule, one line of space between lines, and the
  /// label got a third of one.
  double get labelBlockMm => frame.language == SheetLanguage.arabic
      ? labelMm * 3.2
      : labelMm * 1.6;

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
  final List<({String label, SheetScale scale, double l, double b, double r, double t})>
      _placed = [];

  /// True when a view printed its ratio under its label. A plate that states
  /// no scale must not have printed one: the words and the ratio would be two
  /// answers to the same question on one sheet.
  bool _ratioPrinted = false;

  /// A plate that states no scale is not a drawing at a ratio.
  bool get _notToScale => frame.scale.trim() == SheetFrame.noScale;

  /// Everything the plate could not do as asked, in words. A caller publishes a
  /// plate with an empty list, or tells the man what is wrong with it: a sheet
  /// that quietly drops a view is worse than a sheet that refuses to be made.
  List<String> get problems => List.unmodifiable(_problems);

  /// The sheet's faults of position, as against [problems], which are its
  /// faults of fit.
  ///
  /// A view that is drawn where it was told to be, at the scale the block
  /// states, is not a problem - and two views drawn on top of each other are
  /// exactly that: every check above passes and the sheet is unreadable. The
  /// same for text: a label over a bar, or a note over another note, is two
  /// entities that were each placed correctly.
  ///
  /// Kept apart from [problems] on purpose. A diagnostic that turns an
  /// existing plate red is a change to that plate's contract, and this one is
  /// a report first: nothing here moves a view or refuses a sheet.
  final List<String> _layoutProblems = [];
  List<String> get layoutProblems => List.unmodifiable(_layoutProblems);

  /// What is true of the plate without stopping it: a view whose words print
  /// smaller than the plate's own text, a scale the caller had to take because
  /// the drawing did not fit finer. They are kept apart from [problems] because
  /// a plate that is not drawn is not a plate, and a plate drawn with small
  /// words is a plate a man can still build from - as long as he is told.
  List<String> get notes => List.unmodifiable(_notes);

  double get _u => frame.unitsPerMm;

  /// How much of the drawing area the views fill, on the paper's long side and
  /// its short one, after [build]. A plate with a drawing in a corner of it is a
  /// plate a man has to zoom to read, and the ratio is how that is measured
  /// rather than argued about.
  double fillLong = 0;
  double fillShort = 0;

  /// The cell the largest view took, and the cell it was given, in paper
  /// millimetres: the two numbers [sheet_fit.fillsFrame] is asked about.
  SheetSize _drawnCell = const SheetSize(0, 0);
  SheetSize _givenCell = const SheetSize(0, 0);

  /// The paper a drawing wants: the one that prints it largest.
  ///
  /// A set is printed on one paper, so this is decided once for the set - from
  /// its biggest drawing - and every sheet follows it. The scale cannot do this
  /// job alone: the ladder is coarse (1:50 to 1:25 doubles the drawing), so a
  /// drawing that misses 1:25 by a little sits at 1:50 in the corner of an A3.
  /// Measured on the four plates of this set, the drawing filled 21% to 34% of
  /// an A3 that way.
  static SheetPaper paperFor(
    DxfDocument drawing, {
    double scheduleColumnMm = 70,
    List<String> notes = const [],
    double textMm = 2.8,
    double labelMm = 3.5,
  }) {
    final e = drawing.extent;
    final w = e.maxX - e.minX;
    final h = e.maxY - e.minY;
    if (w <= 0 || h <= 0) return SheetPaper.a3;

    // The rule is the tree's one rule, in sheet_fit.dart: the page that prints
    // the drawing biggest, then the largest step of the ladder that fits it. The
    // page handed in is the paper less the schedule column, because that column
    // is not part of the cell a drawing is fitted to.
    final fit = sheet_fit.paperFor(
      (PaperScale sc) => _contentAt(w, h, sc, labelMm),
      pages: [
        for (final paper in SheetPaper.values)
          SheetSize(paper.widthMm - scheduleColumnMm, paper.heightMm),
      ],
      marginMm: SheetPaper.marginMm,
      titleBlockMm: _blockMm(notes, scheduleColumnMm),
      gapMm: 0,
      ladder: _ladder,
    );
    for (final paper in SheetPaper.values) {
      if ((paper.widthMm - scheduleColumnMm - fit.page.widthMm).abs() < 0.01 &&
          (paper.heightMm - fit.page.heightMm).abs() < 0.01) {
        return paper;
      }
    }
    return SheetPaper.a3;
  }

  /// The ladder the tree prints at, as PaperScale values.
  static final List<PaperScale> _ladder = [
    for (final s in SheetScale.values) PaperScale(1 / s.denominator),
  ];

  /// What the drawing takes on paper at [sc], in millimetres: its own size over
  /// the scale, plus the label under it, which is paper and does not shrink.
  static SheetSize _contentAt(
    double w,
    double h,
    PaperScale sc,
    double labelMm,
  ) => SheetSize(
    w * sc.paperPerModel,
    h * sc.paperPerModel + labelMm + 8,
  );

  /// The title block and the notes at the foot, in paper millimetres.
  static double _blockMm(List<String> notes, double scheduleColumnMm) {
    // The notes wrap to the page, so a narrow page carries more lines than a
    // wide one: measured on the widest paper, a page was offered 6 mm of cell it
    // did not have and the plate came out a scale coarser than the paper could
    // take. The tallest block of any page is the one no page is promised more
    // than it has.
    var tallest = 0.0;
    for (final paper in SheetPaper.values) {
      final f = SheetFrame(
        paper: paper,
        title: '',
        number: '',
        scale: '',
        notes: notes,
        scheduleColumnMm: scheduleColumnMm,
      );
      if (f.notesHeightMm > tallest) tallest = f.notesHeightMm;
    }
    return SheetFrame.blockHeightMm + tallest + SheetFrame.notesAirMm;
  }

  static SheetScale? _toSheetScale(PaperScale sc) {
    for (final x in SheetScale.values) {
      if ((x.denominator - 1 / sc.paperPerModel).abs() < 1e-9) return x;
    }
    return null;
  }

  void place(DxfDocument drawing, {required String label, SheetScale? scale}) =>
      _views.add(_PendingView(drawing, label, scale));

  /// The scale [place] would draw [drawing] at when no scale is stated, so a
  /// caller can stamp it on the title block before the plate is drawn. Measured
  /// for a plate with one view: a plate of two views states 'as noted'.
  SheetScale? scaleFor(DxfDocument drawing) {
    final a = frame.drawingArea;
    final e = drawing.extent;
    final w = e.maxX - e.minX;
    final h = e.maxY - e.minY;
    if (w <= 0 || h <= 0) return null;
    final cell = SheetSize((a.right - a.left) / _u, (a.top - a.bottom) / _u);
    final fit = sheet_fit.largestScaleThatFits(
      (PaperScale sc) => _contentAt(w, h, sc, labelMm),
      cell,
      ladder: _ladder,
    );
    return fit == null ? null : _toSheetScale(fit);
  }

  /// Lays [schedule] into the schedule column, under the ones already there.
  void schedule(ElementSchedule schedule) => _schedules.add(schedule);

  /// A block that belongs to the element and not to its drawing: the numbers
  /// the sheet states about the element. It is drawn in the side column under
  /// the schedule, so the column is not two thirds empty and the drawing is not
  /// asked to carry a paragraph.
  void panel(DxfDocument block) => _panelDoc = block;

  DxfDocument? _panelDoc;

  /// The plate, drawn. The frame first, so nothing the views or the schedule
  /// draw is hidden under a rule.
  DxfDocument build() {
    _problems.clear();
    _notes.clear();
    _placed.clear();
    _ratioPrinted = false;
    final doc = DxfDocument(
      title: '${frame.number} ${frame.title}',
      paperWidthMm: frame.paper.widthMm,
      paperHeightMm: frame.paper.heightMm,
      // The plate is drawn in model units and the layout prints it at the
      // sheet's own scale: one paper millimetre is unitsPerMm units.
      plotScale: frame.unitsPerMm,
    );
    frame.draw(doc);
    _placeViews(doc);
    _drawSchedules(doc);
    _drawPanel(doc);
    _drawNotForConstruction(doc);
    _checkStatedScale(doc);
    _checkSchedules();
    _checkFill();

    // Views over each other, and text over text.
    //
    // Both are invisible to the fit checks: a view is placed inside its cell,
    // at its scale, and a text is placed at its point. What is not checked
    // anywhere is whether the boxes those produced touch. Measured here from
    // the rectangles the placement recorded and from the entities the writer
    // produced, so a sheet that has drifted says so instead of printing.
    _layoutProblems.clear();
    for (var i = 0; i < _placed.length; i++) {
      for (var j = i + 1; j < _placed.length; j++) {
        final a = _placed[i], b = _placed[j];
        if (a.l < b.r - 0.01 &&
            b.l < a.r - 0.01 &&
            a.b < b.t - 0.01 &&
            b.b < a.t - 0.01) {
          _layoutProblems.add(
            '${a.label} and ${b.label} are drawn over each other',
          );
        }
      }
    }
    // Only the drawing area's own text. The title block is the frame's, laid
    // out cell by cell by the frame itself: its labels and their values sit in
    // adjacent cells by design, and the composer's width estimate - a letter
    // count times a height, with an Arabic factor - reads them as touching.
    // A check that reports the frame's own layout is a check nobody reads.
    final area = frame.drawingArea;
    bool inArea(DxfText e) {
      final w = _inkMm(e.text, e.heightMm);
      final l = switch (e.align) {
        DxfAlign.centre => e.at.x - w / 2,
        DxfAlign.right => e.at.x - w,
        _ => e.at.x,
      };
      return l >= area.left - 0.5 &&
          l + w <= area.right + 0.5 &&
          e.at.y >= area.bottom - 0.5 &&
          e.at.y + e.heightMm <= area.top + 0.5;
    }

    final texts = [
      for (final e in doc.entities)
        if (e is DxfText && inArea(e)) e,
    ];
    final boxes = <({int i, double l, double b, double r, double t})>[];
    for (var i = 0; i < texts.length; i++) {
      final e = texts[i];
      final w = _inkMm(e.text, e.heightMm);
      final l = switch (e.align) {
        DxfAlign.centre => e.at.x - w / 2,
        DxfAlign.right => e.at.x - w,
        _ => e.at.x,
      };
      boxes.add((i: i, l: l, b: e.at.y, r: l + w, t: e.at.y + e.heightMm));
    }
    for (var i = 0; i < boxes.length; i++) {
      for (var j = i + 1; j < boxes.length; j++) {
        final a = boxes[i], b = boxes[j];
        if (a.l < b.r - 0.01 &&
            b.l < a.r - 0.01 &&
            a.b < b.t - 0.01 &&
            b.b < a.t - 0.01) {
          _layoutProblems.add(
            'text "${texts[a.i].text}" is over text "${texts[b.i].text}"',
          );
        }
      }
    }
    return doc;
  }

  /// The plate says, before anything else on it, that it cannot be built from.
  ///
  /// The sentence about the missing seismic case is printed in the foot of the
  /// sheet, where a man reads it after he has read the drawing. The bar stands
  /// above the title block - the corner he signs - and it is drawn from the
  /// same condition that prints the sentence: a drawing that carries the note
  /// raises the flag, and the plate that places that drawing draws the bar. One
  /// condition, so the two cannot part.
  void _drawNotForConstruction(DxfDocument doc) {
    if (!_views.any((v) => v.drawing.carriesSeismicGap)) return;
    final b = frame.titleBlockArea;
    final h = frame.u(12);
    final top = b.bottom + b.height + frame.u(3);
    doc.layer('stop', kDxfStopColor);
    doc.solid(
      DxfPoint(b.left, top),
      DxfPoint(b.left + b.width, top),
      DxfPoint(b.left + b.width, top + h),
      d: DxfPoint(b.left, top + h),
      layer: 'stop',
    );
    doc.text(
      frame.language.say(
          'NOT FOR CONSTRUCTION - the seismic case is not in this design'),
      x: b.left + b.width / 2,
      // On the band's centre line, not its foot: a bar whose words hang out of
      // its own edge reads as a mistake, and a mistake is what a man dismisses.
      y: top + h / 2 - frame.u(1.6),
      heightMm: frame.u(5),
      layer: _textLayer,
      align: DxfAlign.centre,
    );
  }

  void _placeViews(DxfDocument doc) {
    if (_views.isEmpty) return;
    final a = frame.drawingArea;
    final gap = frame.u(12);
    final slotH =
        ((a.top - a.bottom) - gap * (_views.length - 1)) / _views.length;
    var top = a.top;

    for (final v in _views) {
      final e = v.drawing.extent;
      final w = e.maxX - e.minX;
      final h = e.maxY - e.minY;
      final availW = a.right - a.left;
      final availH = slotH - frame.u(labelBlockMm);

      if (w <= 0 || h <= 0) {
        _problems.add('${v.label}: the drawing has no geometry to place');
        top -= slotH + gap;
        continue;
      }
      if (availH <= 0) {
        _problems.add(
          '${v.label}: the sheet is too short for ${_views.length} view(s) and '
          // sheet: deliberately English - a composer's diagnostic: returned to the
          // caller and never drawn on a plate.
          'their labels',
        );
        top -= slotH + gap;
        continue;
      }

      // The scale is the tree's own rule (sheet_fit.dart), measured against the
      // cell in paper millimetres: the largest step of the ladder that fits.
      final authored = _commonTextHeight(v.drawing);
      final scale = v.scale ?? scaleFor(v.drawing);
      if (scale == null) {
        _problems.add(
          '${v.label}: ${w.round()} x ${h.round()} units does not fit the '
          'drawing area even at ${SheetScale.values.last.label}, so it is not '
          'drawn',
        );
        top -= slotH + gap;
        continue;
      }

      // Model units in one millimetre of the drawing: the sheet's own units per
      // paper millimetre, over the view's scale.
      final f = _u / scale.denominator;
      final placedW = w * f;
      final placedH = h * f;
      final left = a.left + (availW - placedW) / 2;
      // Centred in its slot, not hung from the top of it: a drawing pinned to the
      // top of a cell that is taller than it leaves one white band at the foot
      // the height of a second drawing, and a reader looks for what is missing
      // there. Two margins of half that read as a margin.
      // The drawing's *ink* is centred, not its bounding box.
      //
      // A plan carries its levels and its notes under the grid, so the box is
      // far taller than the drawing: centring the box put 81 mm of white over
      // the plan and 17 mm under it on S-02, and a sheet like that reads as hung
      // from the ceiling however sound the arithmetic is. The ink is the
      // geometry - lines, pads, circles, dimensions - and the words hang off it
      // into the margin the centring leaves.
      final ink = _inkExtent(v.drawing);
      final slotCentre = top - slotH / 2;
      final double bottom;
      if (ink != null) {
        final inkCentre = (ink.minY + ink.maxY) / 2 * f;
        // Clamped to the slot: the ink is smaller than the box, so centring it
        // can push the box's own top past the sheet's - which is how S-06 was
        // placed above the drawing area the first time this ran.
        final lo = top - slotH;
        final hi = top - placedH;
        final wanted = slotCentre - inkCentre;
        // When centring the ink would push the box out of its slot, the box is
        // what gets centred: a drawing pinned to the top of a cell it does not
        // fill is worse than one centred by its box, and both are better than
        // one drawn above the sheet.
        bottom = wanted < lo || wanted > hi
            ? top - (slotH - placedH) / 2 - placedH
            : wanted;
      } else {
        bottom = top - (slotH - placedH) / 2 - placedH;
      }

      // The element's words are the element's own size - authored for the scale
      // it was drawn at - so they are re-set to the plate's. Proportionally, not
      // by levelling them: a drawing authored with a 140 heading and a 65 note
      // keeps that ratio, and levelling the two to one height makes the note run
      // into the line above it. The most common height becomes the plate's text
      // size; every other keeps its place in the hierarchy.
      final copy = DxfDocument();
      copy.addDrawing(v.drawing);
      if (authored > 0) {
        final k = textMm * scale.denominator / authored;
        if (k <= 1) {
          copy.scaleText(k);
        } else {
          final printed = authored / scale.denominator;
          // A plate that states no scale does not name one in its own notes
          // either: the words and the ratio would be two answers on one sheet.
          final String atScale = _notToScale ? '' : ' at ${scale.label}';
          // One sentence in the dictionary, with its numbers as slots: the note
          // is read by the man the plate is for, and a note built out of
          // fragments is a note no translator can see whole.
          _notes.add(frame.language.say(
            '{0}: its words print at {1} mm{2}, below the plate\'s {3} mm. They are not enlarged - that runs each line into the one under it - so the drawing\'s own text size is what has to change, or the view drawn at a finer scale.',
            <String>[
              v.label,
              printed.toStringAsFixed(1),
              atScale,
              textMm.toStringAsFixed(1),
            ],
          ));
          // And the floor the whole set is printed at: a word under it is a word
          // a man on site asks somebody else to read for him. The scale cannot
          // fix it - the scale is already the finest that fits this sheet - so
          // the sheet is what has to grow, and the plate says so.
          if (printed < sheet_fit.kMinTextMm - 1e-9) {
            _notes.add(frame.language.say(
              '{0}: the smallest word prints at {1} mm{2}, under the {3} mm floor this set is printed at. The scale is already the finest this sheet carries, so the sheet has to be larger.',
              <String>[
                v.label,
                printed.toStringAsFixed(1),
                atScale,
                sheet_fit.kMinTextMm.toStringAsFixed(1),
              ],
            ));
          }
        }
      }

      doc.addDrawing(
        copy,
        dx: left - e.minX * f,
        dy: bottom - e.minY * f,
        scale: f,
      );
      _placed.add((
        label: v.label,
        scale: scale,
        l: left,
        b: bottom,
        r: left + placedW,
        t: bottom + placedH,
      ));

      // What the plate is worth reading: the drawing against the cell it was
      // given. Kept as the largest of the views, so a plate of two views is
      // measured by the one a man is meant to read.
      final areaW = a.right - a.left;
      final areaH = a.top - a.bottom;
      if (placedW / areaW > fillLong) {
        fillLong = placedW / areaW;
        fillShort = placedH / areaH;
        _drawnCell = SheetSize(placedW / _u, placedH / _u);
        _givenCell = SheetSize(areaW / _u, areaH / _u);
      }

      // The label under the view: what it is and what it is drawn at, read
      // before any number on it.
      // The label under the view: the element's name once, then the scale in
      // the plate's language. Main's catch: the Arabic line and the English line
      // each carried the name and the ratio, so one sentence was printed twice
      // in two languages instead of once in each. The name is Latin on both
      // (it is the mark a schedule is keyed by) and is drawn once.
      final scaleAr = SheetFrame.arabicOf('Scale');
      final arabicLabel = frame.language == SheetLanguage.arabic && scaleAr != null;
      // The label is a pair on an Arabic plate, like every other label: the
      // element's name in Arabic, and the mark's English under it. One line in
      // Latin among pairs reads as a label somebody forgot.
      final labelAr = frame.language.say(v.label);
      doc.text(
        labelAr,
        x: left + placedW / 2,
        y: bottom - frame.u(labelMm) * 1.5,
        heightMm: frame.u(labelMm),
        layer: _textLayer,
        align: DxfAlign.centre,
      );
      // One language, and one line per thing. The mark and the Arabic scale
      // were both set at 2.6 - two texts on one baseline - and the English
      // 'SCALE' under them made three, so the plan's title printed four times
      // inside 30 mm and none of it was readable. The mark survives inside the
      // Arabic label, which carries it; the scale is the plate's own.
      // A plate that states no scale has none to label: the cover is an index,
      // and a ratio set under its name is a measurement the sheet does not have.
      if (!_notToScale) {
        _ratioPrinted = true;
        doc.text(
          arabicLabel ? '$scaleAr ${scale.label}' : 'SCALE ${scale.label}',
          x: left + placedW / 2,
          // Arabic sits lower than Latin at the same height: its descenders
          // reached into the line under it, and on an Arabic plate the scale
          // printed inside the label's own letters.
          y: bottom - frame.u(labelMm) * (arabicLabel ? 3.4 : 2.6),
          heightMm: frame.u(labelMm * 0.62),
          layer: _textLayer,
          align: DxfAlign.centre,
        );
      }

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
      top -= slotH + gap;
    }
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

  /// The element's own block, fitted to the column's width and set on the
  /// column's floor, its words at the plate's own text size.
  void _drawPanel(DxfDocument doc) {
    final p = _panelDoc;
    if (p == null) return;
    final a = frame.scheduleArea;
    final e = p.extent;
    final w = e.maxX - e.minX;
    final h = e.maxY - e.minY;
    if (w <= 0 || h <= 0) return;
    final colW = a.right - frame.u(3) - (a.left + frame.u(3));
    // The block is words, so its size is its text's: it is fitted to the
    // column's width whole, text and all. Placed at the view's scale and having
    // its words re-set afterwards, the long lines grew past the column's edge
    // and ran off the sheet.
    final f = colW * 0.90 / w;
    final placedH = h * f;
    final bottom = a.bottom + frame.u(4);
    if (placedH > a.top - a.bottom) {
      // sheet: deliberately English - a composer's diagnostic: returned to the
      // caller and never drawn on a plate.
      _problems.add('the element block is taller than the schedule column');
      return;
    }
    doc.addDrawing(
      p,
      dx: a.left + frame.u(3) - e.minX * f,
      dy: bottom - e.minY * f,
      scale: f,
    );
  }

  void _drawSchedules(DxfDocument doc) {
    if (_schedules.isEmpty) return;
    final a = frame.scheduleArea;
    var left = a.left + frame.u(3);
    var widthMm = a.right - frame.u(3) - left;
    // The strip is reserved at a fixed width, and a language whose headers are
    // wider than that width used to be reported as a problem and drawn anyway:
    // 'the schedule columns need 71 mm and the column gives 70 mm'. A plate is
    // not published with a header running into its neighbour, so the strip
    // widens to what its own columns need and the drawing beside it keeps the
    // space it was fitted to - the strip gives way, the drawing does not.
    double needed = 0;
    for (final s in _schedules) {
      final cols = _columnStarts(s);
      // The same expression the diagnostic below uses: the last column's start
      // plus the ink of the 'No.' header over it. A width measured with a
      // different rule than the one that judges it is a second opinion, and it
      // reported a strip 1 mm short of itself.
      final w = cols.last + _inkMm(frame.language.say('No.'), 2.2);
      if (w > needed) needed = w;
    }
    if (needed > widthMm) {
      left -= frame.u(needed - widthMm);
      widthMm = needed;
    }
    var y = a.top - frame.u(14);
    final bottomLimit = a.bottom + frame.u(4);

    for (final s in _schedules) {
      if (y - frame.u(20) < bottomLimit) {
        _problems.add(
          '${s.code}: the schedule column has no room left for it; the sheet '
          // sheet: deliberately English - a composer's diagnostic: returned to the
          // caller and never drawn on a plate.
          'needs another column or a second sheet',
        );
        return;
      }
      doc.text(
        frame.language.say('{0} - {1}', [s.code, frame.language.say(s.kind)]),
        x: left,
        y: y,
        heightMm: frame.u(3.6),
        layer: _textLayer,
      );
      y -= frame.u(5.5);
      // What the rows are counted per, wrapped to the column: a basis sentence
      // is written for a man, not measured for a 64 mm column, and an unwrapped
      // one runs out over the drawing.
      final basis = s.basisKey == null
          ? s.basis
          : frame.language.say(s.basisKey!, s.basisArgs);
      y = _wrapped(doc, basis, left, y, frame.u(2.2), widthMm);
      y -= frame.u(4);

      // The columns are laid out from the words and the numbers that go in
      // them, not from a fixed pitch: at a fixed pitch the four English headers
      // fit and the Arabic ones run into each other - "طول القص" is 20 mm at the
      // height this sheet sets its schedule in - and a header that runs into
      // its neighbour is a man reading a length off the count column.
      final cols = _columnStarts(s);
      if (cols.last + _inkMm(frame.language.say('No.'), 2.2) > widthMm) {
        _problems.add(
          '${s.code}: the schedule columns need ${(cols.last + 12).toStringAsFixed(0)} '
          'mm and the column gives ${widthMm.toStringAsFixed(0)} mm; the widest '
          // sheet: deliberately English - a composer's diagnostic: returned to the
          // caller and never drawn on a plate.
          'word in a header sets the pitch',
        );
      }
      // The header, at the x of each column's own numbers, so a number is read
      // under its own word.
      doc.text(frame.language.say('MARK'),
          x: left + frame.u(cols[0]), y: y, heightMm: frame.u(2.2), layer: _textLayer);
      doc.text(
        frame.language.say('BAR'),
        x: left + frame.u(cols[1]),
        y: y,
        heightMm: frame.u(2.2),
        layer: _textLayer,
      );
      doc.text(
        frame.language.say('CUT'),
        x: left + frame.u(cols[2]),
        y: y,
        heightMm: frame.u(2.2),
        layer: _textLayer,
      );
      doc.text(
        frame.language.say('No.'),
        x: left + frame.u(cols[3]),
        y: y,
        heightMm: frame.u(2.2),
        layer: _textLayer,
      );
      // The rule under the header, clear of the words above it: a rule through
      // a header's descenders is a header nobody reads.
      y -= frame.u(3.0);
      doc.line(left, y, a.right - frame.u(3), y, layer: _textLayer);
      y -= frame.u(4.5);

      for (final r in s.rows) {
        if (y - frame.u(14) < bottomLimit) {
          _problems.add(
            '${s.code}: ${s.rows.length} rows do not fit the schedule column; '
            // sheet: deliberately English - a composer's diagnostic: returned to the
            // caller and never drawn on a plate.
            'the sheet would print a table short of its own steel',
          );
          return;
        }
        y -= frame.u(4.2);
        doc.text(r.mark,
            x: left + frame.u(cols[0]),
            y: y,
            heightMm: frame.u(2.4),
            layer: _textLayer);
        doc.text(
          r.counted ? r.barLabel : frame.language.say('not counted'),
          x: left + frame.u(cols[1]),
          y: y,
          heightMm: frame.u(2.4),
          layer: _textLayer,
        );
        // A row with no number prints its reason where its numbers would be,
        // and prints nothing in the two cells it has no number for: a '-' under
        // a reason is a cell a man reads as a zero.
        if (r.counted) {
          doc.text(
            r.cutMm.toStringAsFixed(0),
            x: left + frame.u(cols[2]),
            y: y,
            heightMm: frame.u(2.4),
            layer: _textLayer,
          );
          doc.text(
            '${r.count}',
            x: left + frame.u(cols[3]),
            y: y,
            heightMm: frame.u(2.4),
            layer: _textLayer,
          );
        }
        // Where the bar sits, under its own mark: a row read off the table is
        // placed on the drawing by this line, not by the mark alone.
        // The engine writes the role in English and does not know a language
        // exists; the plate asks the dictionary for it. One key per role, shared
        // by every element's column, so a beam and a wall do not name the same
        // bar two ways.
        // The plate joins the role and the place, in its own order and with its
        // own comma: the engine hands them over apart so the sentence is not
        // already written in English when it reaches the paper.
        // The plate's own language, not the engine's: a row that carries its
        // key is looked up here, and a row that carries only a finished
        // sentence is drawn as it came.
        final said = r.counted
            ? frame.language.say(r.role)
            : r.cannotCountKey == null
                ? frame.language.say(r.cannotCount)
                : frame.language.say(r.cannotCountKey!, r.cannotCountArgs);
        final place = frame.language.say(r.position);
        // The order is the plate's: English names the bar and then where it
        // sits, Arabic names where it sits and then the bar. A line that ends
        // on the place reads as though the place were an afterthought.
        final arabic = frame.language == SheetLanguage.arabic;
        final under = place.isEmpty
            ? said
            : arabic
            ? '\u2066$place\u2069، \u2066$said\u2069'
            : '$said, $place';
        y -= frame.u(3.4);
        y = _wrapped(doc, under, left, y, frame.u(1.9), widthMm);
        y -= frame.u(0.8);
      }

      y = _wrapped(
        doc,
        frame.language.say('steel {0} kg', [s.totalKg.toStringAsFixed(1)]),
        left,
        y,
        frame.u(2.2),
        widthMm,
      );
      y -= frame.u(8);
    }
  }

  /// Draws [s] wrapped to [widthUnits] at [heightUnits], and returns the y of the
  /// next free line under it. The character budget is the width over the width a
  /// character takes at that height, so a line that fits the column is a line
  /// that stays inside it.
  double _wrapped(
    DxfDocument doc,
    String s,
    double x,
    double y,
    double heightUnits,
    double widthUnits,
  ) {
    final chars = (widthUnits / (heightUnits * textAspect)).floor().clamp(8, 200);
    // An Arabic paragraph is anchored on its right edge: its first word sits at
    // the right of the column, and a line wrapped and drawn from the left reads
    // ragged on the side the eye starts from.
    final arabic = frame.language == SheetLanguage.arabic;
    final right = x + widthUnits;
    for (final line in SheetFrame.wrap(s, chars)) {
      doc.text(
        line,
        x: arabic ? right : x,
        y: y,
        heightMm: heightUnits,
        layer: _textLayer,
        align: arabic ? DxfAlign.right : DxfAlign.left,
      );
      y -= heightUnits * 1.6;
    }
    return y;
  }

  /// A view drawn at a scale the title block does not state is a plate that
  /// lies about its own scale. Only 'as noted' may cover views of two scales.
  void _checkStatedScale(DxfDocument doc) {
    final stated = frame.scale.trim();
    if (stated.isEmpty) {
      // sheet: deliberately English - a composer's diagnostic: returned to the
      // caller and never drawn on a plate.
      _problems.add('the title block states no scale');
      return;
    }
    // sheet: deliberately English - a composer's diagnostic: returned to the
    // caller and never drawn on a plate.
    if (stated.toLowerCase() == 'as noted') return;
    // A plate that states no scale is not a drawing at a ratio: the cover is an
    // index laid out on a sheet, and there is nothing on it to measure off.
    if (stated == SheetFrame.noScale) {
      // The plate states no scale, so the check is that it says so and says
      // nothing else: the words are printed in the scale cell, and no view
      // printed a ratio under its label.
      if (frame.scaleText.trim().isEmpty) {
        _problems.add(frame.language.say(
          'the title block states no scale and does not say so',
        ));
      }
      // And nothing on the sheet carries a ratio, wherever it came from: a
      // drawing whose own text says 1:20 states a scale this plate says it
      // does not have, and a reader takes the number over the words.
      for (final e in doc.entities) {
        if (e is! DxfText) continue;
        if (!RegExp(r'\b1\s*:\s*\d+').hasMatch(e.text)) continue;
        _problems.add(frame.language.say(
          'the title block states no scale and the sheet prints one: {0}',
          <String>['"${e.text.trim()}"'],
        ));
      }
      return;
    }
    for (final p in _placed) {
      if (p.scale.label != stated) {
        _problems.add(
          '${p.label} is drawn at ${p.scale.label} but the title block states '
          '$stated',
        );
      }
    }
  }

  /// A plate is not published with a bar it cannot count. A row that says why it
  /// has no number is honest on a working sheet and fatal on a shop drawing: a
  /// man reads the schedule for the steel he is to fix, and a row he cannot cut
  /// from is a row he guesses at. The plate is refused until the element's design
  /// gives the row its number.
  void _checkSchedules() {
    for (final s in _schedules) {
      final short = s.rows.where((r) => !r.counted).map((r) => r.mark).toList();
      if (short.isEmpty) continue;
      final message =
          '${s.code}: ${short.length} row(s) carry no number '
          // sheet: deliberately English - a composer's diagnostic: returned to the
          // caller and never drawn on a plate.
          '(${short.join(', ')}); a plate is not published with steel nobody '
          'can cut';
      if (publishWithGaps) {
        _notes.add('$message - each row prints why in place of its number');
      } else {
        _problems.add(message);
      }
    }
  }

  /// A plate with the drawing in a corner of it is a plate a man zooms to read.
  /// Measured, not argued: what the views fill of the cell they were given. It
  /// is a note rather than a problem because a plate drawn small is still a
  /// plate, and the caller decides whether it is worth publishing.
  void _checkFill() {
    if (_placed.isEmpty) return;
    if (sheet_fit.fillsFrame(_drawnCell, _givenCell)) return;
    _notes.add(
      'the drawing fills ${(fillLong * 100).round()}% of the cell across and '
      '${(fillShort * 100).round()}% down; the next standard scale does not fit, '
      // sheet: deliberately English - a composer's diagnostic: returned to the
      // caller and never drawn on a plate.
      'so the sheet is what has to change (a smaller paper, or a drawing laid '
      'out tighter)',
    );
  }

  /// Where each column starts, measured from the widest thing that goes in it:
  /// the word that heads it or the value under it, whichever is longer, and a
  /// gap between neighbours. Both the header and the rows read this list, so a
  /// number cannot land under another column's word.
  List<double> _columnStarts(ElementSchedule s) {
    final heads = [
      frame.language.say('MARK'),
      frame.language.say('BAR'),
      frame.language.say('CUT'),
      frame.language.say('No.'),
    ];
    final widest = [for (final h in heads) _inkMm(h, 2.2)];
    for (final r in s.rows) {
      final vals = [
        r.mark,
        r.counted ? r.barLabel : frame.language.say('not counted'),
        r.counted ? r.cutMm.toStringAsFixed(0) : '',
        r.counted ? '${r.count}' : '',
      ];
      for (var i = 0; i < 4; i++) {
        final w = _inkMm(vals[i], 2.4);
        if (w > widest[i]) widest[i] = w;
      }
    }
    final out = <double>[];
    var x = 0.0;
    for (var i = 0; i < 4; i++) {
      out.add(x);
      x += widest[i] + 2.5;
    }
    return out;
  }

  /// The ink a string takes, from the count of its characters: a control mark
  /// is not ink, and Arabic letters join, so they are set wider per character
  /// than Latin ones at the same height.
  /// The box the drawing's geometry occupies, in its own units, or null when
  /// it has none. Words are left out on purpose: a plan's notes and levels are
  /// not what a reader centres on, and counting them puts the drawing low.
  static ({double minY, double maxY})? _inkExtent(DxfDocument d) {
    double? lo, hi;
    void y(double v) {
      if (lo == null || v < lo!) lo = v;
      if (hi == null || v > hi!) hi = v;
    }

    for (final e in d.entities) {
      if (e is DxfText) continue;
      if (e is DxfPolyline) {
        for (final p in e.points) {
          y(p.y);
        }
      } else if (e is DxfLine) {
        y(e.a.y);
        y(e.b.y);
      } else if (e is DxfCircle) {
        y(e.centre.y - e.radiusMm);
        y(e.centre.y + e.radiusMm);
      } else if (e is DxfArc) {
        y(e.centre.y - e.radiusMm);
        y(e.centre.y + e.radiusMm);
      } else if (e is DxfDimension) {
        y(e.a.y);
        y(e.b.y);
      }
    }
    if (lo == null || hi == null) return null;
    return (minY: lo!, maxY: hi!);
  }

  static double _inkMm(String s, double heightMm) =>
      plateTextWidthMm(s, heightMm);

  static const String _textLayer = SheetFrame.textLayer;
}


/// The ink a string takes on a plate, in paper millimetres.
///
/// One rule for the pitch that lays the columns out and for the word that is
/// drawn in them. There were two: this file reserved 0.62 of the height per
/// character and the renderer advanced 0.55 of a line box that is 1.32 times
/// the height - 0.726. A column pitched at 0.62 printed `Ø16@165` and `2734`
/// on top of each other, and the row on the shop drawing read `Ø16@1652734`:
/// a man cannot cut a bar from that, and the row was counted as if he could.
///
/// The advance per character is the renderer's, because the renderer is what
/// puts ink on the paper; the sheet only reserves room for it.
double plateTextWidthMm(String s, double heightMm, {bool? arabic}) {
  final inked = withoutIsolates(s);
  final bool ar = arabic ?? RegExp(r'[\u0600-\u06FF]').hasMatch(inked);
  return inked.length * heightMm * (ar ? _arabicAdvance : _latinAdvance);
}

/// The advance per character, over the height the sheet gives the word.
///
/// Latin is the renderer's own: it sets a line box 1.32 times the height and
/// advances 0.55 of that box. Arabic is the number this file already carried,
/// 1.0, because it was measured rather than assumed - "طول القص" is 20 mm at the
/// height the schedule is set in - and the renderer's 0.52 was the estimate that
/// printed those words on top of each other.
const double _latinAdvance = 1.32 * 0.55;
const double _arabicAdvance = 1.0;
