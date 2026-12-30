/// One stair view on a canvas: the plan, the side view, the elevation, the
/// section, the step detail.
///
/// The decision each view serves, in one line:
///   plan       how the stair is walked and where the steel runs, from above
///   side view  how deep the waist is and where the bars sit inside it - the
///              two numbers a plan cannot show and a builder cannot guess
///   elevation  which flights exist and how they turn, at the storey's height
///   section    the thickness and the cover the bars are laid to, cut across
///   detail     one step at 1:10, where the waist, the cover and the bar are
///              big enough to measure
///
/// The geometry is `engine/design/stair/stair_drawings.dart`: lines, circles,
/// arrows, dimensions and labels, all in model millimetres with y up. This file
/// does the fit and nothing else - the scale, the centring, the y-flip, a
/// circle's radius from its own diameter, and a dimension tick's midpoint.
/// Every number that appears on the drawing is already in the geometry, because
/// a painter that multiplies two model numbers to find a position is a second
/// source of truth for the drawing.
library;

import 'drawing_words.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../dxf/sheet_pen.dart';
import '../dxf/sheet_fit.dart';
import '../engine/design/stair/stair_drawings.dart';
import '../theme/tokens.dart';
import 'draw_utils.dart';
import 'draw_leader.dart';
import 'text_direction.dart';
import 'drawing_scale.dart';

/// A label style that can draw Arabic.
///
/// A caller's style is a face and a size, not a promise that the face has
/// Arabic glyphs: the sheet's Latin face has none, and every Arabic title on it
/// printed as a row of empty boxes - the words were there all along. The
/// fallback is added in one place instead of at each label, and a style that
/// brings its own fallback keeps it.
TextStyle _arabic(TextStyle? base) => arabicReady(base);


/// The scale each stair view is printed at, on the A3 sheet.
///
/// Fixed, and printed: a view that fills whatever box it is given has a
/// different scale on every sheet, so nothing can be measured off the paper and
/// no scale can honestly be written on it. Each number was chosen so the view
/// fits the sheet's margin box with room for its labels, measured from the
/// model's own extent - not fitted after the fact.
const Map<String, PaperScale> kStairSheetScales = <String, PaperScale>{
  'PLAN': PaperScale(1 / 30),
  'SIDE VIEW': PaperScale(1 / 40),
  'ELEVATION': PaperScale(1 / 50),
  'SECTION': PaperScale(1 / 20),
  'DETAIL A': PaperScale(1 / 10),
};

/// The dimensions each view must carry, by the start of their text.
///
/// A view without them is not a drawing of that view: a side view with no run
/// and no rise is a picture of a stair, and a section with no cover is a
/// section nobody can lay steel to. The test fails on a missing one, whatever
/// the reason for it.
const Map<String, List<String>> kStairRequiredDims = <String, List<String>>{
  'PLAN': <String>['2.30 m', '2.37 m'],
  'SIDE VIEW': <String>['RUN', 'RISE', 'T ', 'R ', 'CRANK'],
  'ELEVATION': <String>['STOREY'],
  'SECTION': <String>['t ', 'c ', 'GOING', 'RISER'],
  'DETAIL A': <String>['t ', 'c ', 'GOING', 'RISER', '@'],
};

/// The scales a sheet may print at, coarsest first: the ladder a view is fitted
/// to when it has a sheet of its own.
///
/// A fixed scale per view is a guess made before the paper is known. The sheet
/// tries these from the finest and takes the first that fits its box after the
/// caption block is reserved - so a view that could print at 1:20 is not
/// printed at 1:40 because a table said so.
/// The steps this sheet is allowed to print at. They live in
/// `dxf/sheet_fit.dart`, beside the page-fitting rule the shop drawings use, so
/// the two of us print the same drawing at the same scale.
const List<PaperScale> kPaperScaleLadder = kSheetScaleLadder;

/// The scale each view prints at when it has a sheet of its own.
///
/// A sheet per view is not a demotion: on A4 a view gets 190 mm of width and
/// 244 mm of height, so the plan goes to 1:20 and the elevation to 1:30 - finer
/// than the same views on a shared A3, where five of them at 2.5 mm text do not
/// fit and the scales had to come down to 1:40 and 1:50.
const Map<String, PaperScale> kStairViewSheetScales = <String, PaperScale>{
  'PLAN': PaperScale(1 / 20),
  'SIDE VIEW': PaperScale(1 / 40),
  'ELEVATION': PaperScale(1 / 30),
  'SECTION': PaperScale(1 / 10),
  'DETAIL A': PaperScale(1 / 5),
};

/// The rows the five views are laid on, on one A3 sheet.
///
/// Five views at trade scales do not fit side by side: their widths add to more
/// than the sheet. Packed into rows and measured - **with the labels counted,
/// which the first packing did not do** - they take 242 mm of the 277 mm
/// between the margins: 123 for the top row, 113 for the second, and the gap.
///
/// The scales were 1:20 / 1:25 / 1:25 / 1:10 / 1:5 and the packing read 250 of
/// 277 mm, because it measured the geometry's lines only. A label is part of
/// the drawing: counted, the same five views need 437 mm of height - 1.6
/// sheets - and the three widest have to come to 1:30 to sit on one. The
/// drawing that fits the paper is the one that was measured honestly.
const List<List<String>> kStairSheetRows = <List<String>>[
  <String>['SIDE VIEW', 'SECTION'],
  <String>['ELEVATION', 'PLAN', 'DETAIL A'],
];

/// The scale a view prints at, by its title.
PaperScale stairSheetScale(StairView v) =>
    kStairSheetScales[v.title] ?? const PaperScale(1 / 25);

/// Draws one [StairView]. Nothing here decides what the stair is.
class StairViewPainter extends CustomPainter {
  StairViewPainter({
    required this.view,
    required this.t,
    this.labelStyle,
    this.ground,
    this.paper,
    this.frameMarginMm = 10,
  });

  final StairView view;
  final AppTokens t;

  /// The face the labels are set in. The painter has no widget tree and so no
  /// theme to read one from: the caller passes the deck's own label style, and
  /// a test passes one built on a face it has loaded. Without a style the
  /// labels fall back to the platform's, which in a test is a row of boxes.
  final TextStyle? labelStyle;

  /// The colour behind the words. A label drawn over a step line is a label a
  /// line runs through, so every label clears its own patch first.
  final Color? ground;

  /// The width the labels may run to, in pixels: the drawing's own width.
  double _boxWidth = 320;

  /// The sheet this drawing is going onto, when it is going onto paper.
  ///
  /// A painter on a screen has no sheet: it is fitted to a card and its text is
  /// sized to be read on that card. A painter that is plotting an A3 gives the
  /// paper scale here, and every size on the drawing becomes a millimetre on
  /// paper with the floors enforced. Same drawing, two scales.
  final DrawingScale? paper;

  /// The margin this view keeps inside its own frame, in millimetres of paper.
  /// A view on a sheet of its own keeps ten; a view placed in a cell of a sheet
  /// that already has margins keeps none, or the two margins add up.
  final double frameMarginMm;

  /// The canvas being painted, so a label that would run off the sheet can be
  /// pulled back onto it.
  Size _size = Size.zero;

  /// Every text size and pen weight this painter actually used, in pixels, for
  /// the test that holds the sheet to its floors. A drawing is not checked by
  /// reading the code that draws it: it is checked on what came out.
  @visibleForTesting
  final List<double> paintedTextPx = <double>[];
  @visibleForTesting
  final List<double> paintedStrokePx = <double>[];

  /// Where every label ended up, in pixels, and the text in it, for the test
  /// that holds the sheet to its margins and to the lines.
  @visibleForTesting
  final List<Rect> paintedLabelRects = <Rect>[];
  @visibleForTesting
  final List<String> paintedLabelTexts = <String>[];

  /// Every concrete and rebar line drawn, in pixels. A label that sits on one
  /// of these is a label the line runs through - the fault that put `RISER 167`
  /// along the riser it measures.
  @visibleForTesting
  final List<List<Offset>> paintedLines = <List<Offset>>[];

  /// Every leader drawn, as its two ends: the entity it comes off and the edge
  /// of the label it points at. A leader whose first point is not on a line is
  /// a leader pointing at nothing, which is what `@200 c/c` did on the detail.
  @visibleForTesting
  final List<List<Offset>> paintedLeaders = <List<Offset>>[];

  /// Every arrowhead on a dimension line, as the box it occupies in pixels: a
  /// dimension is a dimension line, two witnesses and two heads, and a test
  /// that only sees the line is a test that passes on a string beside a
  /// drawing.
  @visibleForTesting
  final List<Rect> paintedDimArrows = <Rect>[];

  /// Every arrowhead drawn, as the box it occupies in pixels.
  ///
  /// A direction arrow without a head is a line, and a line with `UP` written
  /// beside it does not say which end is up. The head is a paper size, like
  /// every other mark on the sheet, so it is a head a reader can see at 1:50
  /// and not a thickening of the line.
  @visibleForTesting
  final List<Rect> paintedArrowHeads = <Rect>[];

  /// Every witness line this painter drew to connect a dimension to the thing
  /// it measures, and every dimension it refused to draw because there was
  /// nothing to measure.
  @visibleForTesting
  final List<List<Offset>> paintedWitnesses = <List<Offset>>[];
  @visibleForTesting
  final List<String> droppedDims = <String>[];

  /// Every dimension drawn, as the two points it measures between, in pixels.
  @visibleForTesting
  final List<List<Offset>> paintedDims = <List<Offset>>[];

  /// The points each drawn dimension measures between, in pixels: the features,
  /// before the offset that puts the number outside the drawing.
  @visibleForTesting
  final List<List<Offset>> paintedDimTargets = <List<Offset>>[];

  /// The text of every dimension drawn, for the test that holds a view to the
  /// numbers it must carry.
  @visibleForTesting
  final List<String> paintedDimTexts = <String>[];

  /// Everything this painter actually put ink on, in pixels of its own canvas.
  ///
  /// The cell a view is given is measured by the composer, and the composer
  /// measuring the right rectangle proves nothing about what the painter drew
  /// inside it: a view that overruns its cell passes every test that reads the
  /// cell. So the painter reports what it drew and the test holds that to the
  /// cell - the drawing is checked, not the box.
  Rect? _drawn;

  @visibleForTesting
  Rect? get paintedBounds => _drawn;

  void _see(Rect r) {
    if (r.left.isNaN || r.top.isNaN) return;
    // Only what survives the clip is ink on the paper: a line the cell cuts is
    // not drawn, and counting it would report an overrun the reader cannot see.
    final Rect? clip = _clip;
    final Rect seen = clip == null ? r : r.intersect(clip);
    if (seen.width < 0 || seen.height < 0) return;
    _drawn = _drawn == null ? seen : _drawn!.expandToInclude(seen);
  }

  Rect? _clip;

  /// The part of the canvas the drawing itself may use: the canvas less the
  /// caption block at its foot. A label that is pushed into the caption band
  /// lands on a sentence, so the band is out of bounds for the drawing.
  Rect _drawBox = Rect.zero;

  /// Labels the drawing had no room for, printed in the caption block instead.
  final List<String> _unplaced = <String>[];

  /// The box the drawing's own solid marks occupy - lines, circles, bars - with
  /// the dimensions and their guides left out. A dimension is a claim about
  /// something inside this box; one that reaches outside it is measuring a
  /// shape the view does not show.
  Rect? _solid;
  @visibleForTesting
  Rect? get solidBounds => _solid;

  void _seePoints(Offset a, Offset b) => _see(Rect.fromPoints(a, b));

  /// The nearest point on any line the drawing has drawn, in pixels.
  ///
  /// Returns null when there is nothing to point at: a leader is a statement
  /// about where something is, and a drawing with nothing there makes none.
  Offset? _nearestOnLines(Offset p) {
    Offset? best;
    double bestD = double.infinity;
    for (final List<Offset> l in paintedLines) {
      final Offset a = l[0], b = l[1];
      final Offset ab = b - a;
      final double len2 = ab.dx * ab.dx + ab.dy * ab.dy;
      // The parameter is clamped to the segment: the nearest point on the
      // infinite line can sit past the end of the line, and a point past the
      // end is not on the drawing.
      final double t = len2 < 1e-9
          ? 0.0
          : (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
      final Offset on = a + ab * t;
      final double d = (on - p).distance;
      if (d < bestD) {
        bestD = d;
        best = on;
      }
    }
    return best;
  }

  Color _colour(SheetLayer l) => switch (l) {
    // On paper the steel is a line weight, not a colour: blue at a 0.35 mm pen
    // plots as the palest thing on the sheet, and a bar drawn pale is a bar a
    // builder misses. The screen keeps its blue, because there it separates the
    // steel from the concrete at a glance.
    SheetLayer.rebar => paper == null ? t.steel : t.text,
    SheetLayer.concrete => t.concrete,
    SheetLayer.hidden => t.muted.withValues(alpha: 0.55),
    SheetLayer.dim => t.muted.withValues(alpha: 0.9),
    SheetLayer.text => t.text,
    SheetLayer.annotation => t.muted,
  };

  @override
  void paint(Canvas canvas, Size size) {
    _boxWidth = math.max(80, size.width - 8);
    _size = size;
    // First line of every painter that draws inside a rectangle: nothing leaves
    // it. A cell that is computed right and a drawing that runs out of it looks
    // like a cell that is wrong, and the next reader moves the wrong number.
    _clip = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.clipRect(_clip!);
    if (view.segs.isEmpty && view.circles.isEmpty) {
      _empty(canvas, size);
      return;
    }

    // The fit is the painter's whole arithmetic, and it is taken on what the
    // view actually holds: the geometry is not obliged to start at the origin
    // (the side view runs back under the bottom landing, so its x is negative),
    // and a label anchored below the lowest line is still part of the drawing.
    // Fitting the declared extent instead pushed the plan's title off the
    // bottom of its own box.
    // A note is a sentence about the drawing, not a mark on it: at print scale
    // it lands on the slope it describes, and on a card it floats in whatever
    // corner its anchor happens to be in. The sheet prints them numbered in a
    // block below the drawing, and so does this.
    // Two kinds of text, and they live in two places.
    //
    // A label names something on the drawing: `T 297`, `WAIST`, `S1`. A
    // sentence about the drawing - the view's own title, the notes, the line
    // that says how many goings and risers a flight has - is not a mark on it:
    // at 2.5 mm on paper those sentences are wider than the drawing they
    // describe, and anchored in model millimetres they land on each other in
    // the last two millimetres of the cell. They go in a caption block below
    // the drawing, in the order they are given, one line each at 1.2 times the
    // text height.
    final double captionPx = paper?.textPx(DrawingScale.minTextMm) ?? 10;
    final double captionGap = paper?.px(1.2) ?? 3;
    double captionWidthPx(SheetText s) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: drawingText(s.text),
          style: _style(captionPx, bold: s.bold),
        ),
        textDirection: directionOf(drawingText(s.text)),
        maxLines: 1,
      )..layout();
      return tp.width;
    }

    final List<SheetText> notes =
        view.texts.where((SheetText s) => s.isNote).toList();
    final List<SheetText> captions = <SheetText>[];
    final List<SheetText> marks = <SheetText>[];
    // A label that would land on a label already taken is not a label any more:
    // it goes in the caption block. The drawing keeps the labels it has room
    // for, and the rest are still on the sheet, one per line, instead of two
    // sentences printed on top of each other.
    for (final SheetText s in view.texts) {
      if (s.isNote) continue;
      // A text wider than a quarter of the drawing is a sentence, not a label;
      // and the view's own title is the caption block's heading, always - a
      // title anchored in model millimetres lands on whatever is drawn at that
      // point, and a sheet whose title is hidden under a dimension is a sheet
      // nobody can file.
      final bool sentence = drawingText(s.text).trim() == drawingText(view.title).trim() ||
          captionWidthPx(s) > size.width * 0.25;
      (sentence ? captions : marks).add(s);
    }

    // The notes block, measured rather than counted.
    //
    // It used to be `6 + notes.length * 13` pixels: thirteen pixels of line at
    // whatever size the text happened to be, which on paper was a band sized in
    // screen units holding text set in paper millimetres. The band is now
    // measured from the lines the text really takes at the width the drawing
    // has, and it is part of the cell rather than an overflow inside it.
    final double notePx = captionPx;
    final double noteGapPx = captionGap;
    double noteBand = 0;
    final List<TextPainter> notePainters = <TextPainter>[];
    final List<TextPainter> captionPainters = <TextPainter>[];
    for (final SheetText c in captions) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: drawingText(c.text),
          style: _style(captionPx, bold: c.bold)
              .copyWith(color: c.bold ? t.text : t.muted),
        ),
        textDirection: directionOf(drawingText(c.text)),
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: math.max(40, size.width - 12));
      captionPainters.add(tp);
      noteBand += tp.height + captionGap;
    }
    for (final SheetText n in notes) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: drawingText(n.text),
          style: _style(notePx).copyWith(color: t.muted),
        ),
        textDirection: directionOf(drawingText(n.text)),
        maxLines: 3,
        ellipsis: '…',
      )..layout(maxWidth: math.max(40, size.width - 26));
      notePainters.add(tp);
      noteBand += tp.height + noteGapPx;
    }
    if (noteBand > 0) noteBand += 6;
    // Room on the right for a dimension label that stands outside its own line
    // (the section's `t`), and at the foot for the notes block.
    // The drawing is fitted inside the margin, not inside the canvas: a label
    // that lands on the trim is a label that has to be pushed back, and pushing
    // it back puts it on top of the one above it. Fit where the paper allows.
    final double edge = paper == null ? 4.0 : paper!.px(frameMarginMm);
    final Rect box = Rect.fromLTWH(
      edge,
      edge,
      math.max(20, size.width - 2 * edge - 24),
      math.max(20, size.height - 2 * edge - noteBand),
    );
    _drawBox = box;

    final _Bounds b = _bounds(marks);
    final double wMm = math.max(b.width, 1);
    final double hMm = math.max(b.height, 1);
    // A declared scale decides the fit; without one the view fills the space it
    // was given and the scale is whatever came out. A sheet that prints a scale
    // it was not drawn at is worse than one that prints none.
    final double fitted = math.min(box.width / wMm, box.height / hMm);
    final double scale = paper?.scale == null ? fitted : paper!.pxPerMm;
    // Centred when it fits, and held to the box's top-left when it does not:
    // a drawing at a declared scale can be wider than the sheet, and the part
    // that does not fit is cut at the margin rather than printed over the trim.
    final double drawnW = wMm * scale, drawnH = hMm * scale;
    final double dx = drawnW <= box.width
        ? box.left + (box.width - drawnW) / 2
        : box.left;
    final double dy = drawnH <= box.height
        ? box.top + (box.height - drawnH) / 2
        : box.top;
    Offset at(SheetPoint p) =>
        Offset(dx + (p.x - b.minX) * scale, dy + (b.maxY - p.y) * scale);

    // Nothing is drawn outside the margin: a sheet is trimmed there.
    canvas.save();
    canvas.clipRect(box);

    // Lines first, then the dimension lines, then the labels, so a label is
    // never buried under the line it belongs to.
    for (final SheetSeg s in view.segs) {
      if (s.layer == SheetLayer.concrete ||
          s.layer == SheetLayer.rebar ||
          s.layer == SheetLayer.hidden) {
        paintedLines.add(<Offset>[at(s.a), at(s.b)]);
        final Rect r = Rect.fromPoints(at(s.a), at(s.b));
        _solid = _solid == null ? r : _solid!.expandToInclude(r);
      }
      // The geometry's own witness lines are guides, not entities: a dimension
      // may end on one, and a witness is not something a builder builds.
      if (s.layer == SheetLayer.dim) {
        paintedWitnesses.add(<Offset>[at(s.a), at(s.b)]);
      }
      _seePoints(at(s.a), at(s.b));
      final Paint paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke(_penMm(s))
        ..color = _colour(s.layer);
      if (s.dashed) {
        drawDashedLine(canvas, at(s.a), at(s.b), paint, dash: 6, gap: 4);
      } else {
        canvas.drawLine(at(s.a), at(s.b), paint);
      }
    }

    for (final SheetCircle c in view.circles) {
      final double r = math.max(0.8, c.diaMm / 2 * scale);
      _see(Rect.fromCircle(center: at(c.centre), radius: r));
      canvas.drawCircle(
        at(c.centre),
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke(SheetPen.bar)
          ..color = _colour(c.layer),
      );
    }

    for (final SheetDim d in view.dims) {
      final double len = (SheetPoint(d.b.x - d.a.x, d.b.y - d.a.y)).length;
      if (len > 1e-9) {
        final double nx = -(d.b.y - d.a.y) / len * d.offset;
        final double ny = (d.b.x - d.a.x) / len * d.offset;
        _seePoints(
          at(SheetPoint(d.a.x + nx, d.a.y + ny)),
          at(SheetPoint(d.b.x + nx, d.b.y + ny)),
        );
      }
      _dimension(canvas, d, at, scale);
    }

    for (final SheetArrow a in view.arrows) {
      final Paint paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke(SheetPen.link)
        ..color = _colour(a.layer);
      _seePoints(at(a.from), at(a.to));
      _arrow(canvas, at(a.from), at(a.to), paint);
      if (a.label.isNotEmpty) {
        _label(
          canvas,
          drawingText(a.label),
          at(a.to) + const Offset(4, -4),
          heightMm: 45,
          scale: scale,
          align: SheetAlign.left,
          colour: _colour(SheetLayer.text),
        );
      }
    }

    for (final SheetText s in marks) {
      _label(
        canvas,
        drawingText(s.text),
        at(s.at),
        heightMm: s.heightMm,
        scale: scale,
        align: s.align,
        colour: s.bold ? t.text : t.muted,
        bold: s.bold,
        leader: s.leader == null ? null : at(s.leader!),
      );
    }

    canvas.restore();

    final String? scaleLabel = paper?.scaleLabel;
    if (scaleLabel != null) {
      drawSheetText(
        canvas,
        scaleLabel,
        Offset(_size.width - edge, _size.height - edge),
        // The scale is a number a man measures against, so it is printed in the
        // sheet's text colour and not in the grey of a caption: at 1.5 mm of
        // grey it read as a smudge in the corner of the sheet.
        _style(paper!.textPx(DrawingScale.minTextMm)).copyWith(color: t.text),
        align: Alignment.bottomRight,
        maxWidth: _boxWidth,
        background: ground,
      );
    }

    double noteY = box.bottom + 6;
    // The caption block first: the view's own title, then the sentences about
    // it, then the numbered notes. One column, top to bottom, nothing on top of
    // anything else.
    final double bandLeft = math.max(6, edge);
    // One line at a time, each below the last: the band is a column, and a line
    // that starts before the one above it ends is two sentences on top of each
    // other however the sizes came out.
    double lastBottom = noteY - 1;
    for (final TextPainter tp in captionPainters) {
      if (noteY < lastBottom + 1) noteY = lastBottom + 1;
      lastBottom = noteY + tp.height;
      tp.paint(canvas, Offset(bandLeft, noteY));
      _see(Rect.fromLTWH(0, noteY, size.width, tp.height));
      paintedLabelRects.add(
          Rect.fromLTWH(bandLeft, noteY, tp.width, tp.height));
      noteY += tp.height + captionGap;
    }
    for (var i = 0; i < notePainters.length; i++) {
      final TextPainter tp = notePainters[i];
      if (noteY < lastBottom + 1) noteY = lastBottom + 1;
      lastBottom = noteY + tp.height;
      final TextPainter number = TextPainter(
        text: TextSpan(
          text: '${i + 1}.',
          style: _style(notePx).copyWith(color: t.muted),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.drawRect(
        Rect.fromLTWH(bandLeft - 2, noteY, size.width - 2 * bandLeft + 4,
            tp.height),
        Paint()..color = (ground ?? Colors.white).withValues(alpha: 0.85),
      );
      number.paint(canvas, Offset(bandLeft, noteY));
      tp.paint(canvas, Offset(bandLeft + number.width + 3, noteY));
      _see(Rect.fromLTWH(0, noteY, size.width, tp.height));
      noteY += tp.height + noteGapPx;
    }
    // The labels the drawing had no room for, in the block, in their own words.
    for (final String text in _unplaced) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: text,
          style: _style(notePx).copyWith(color: t.muted),
        ),
        textDirection: directionOf(text),
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: math.max(40, size.width - 2 * bandLeft));
      if (noteY + tp.height > size.height - 2) break;
      tp.paint(canvas, Offset(bandLeft, noteY));
      paintedLabelRects.add(Rect.fromLTWH(bandLeft, noteY, tp.width, tp.height));
      _see(Rect.fromLTWH(0, noteY, size.width, tp.height));
      noteY += tp.height + noteGapPx;
    }
  }

  /// A view with nothing in it is a state, not a blank: the geometry comes back
  /// empty with a note saying why (a stair whose grade is not entered has no
  /// marks to draw), and the note is the whole drawing.
  void _empty(Canvas canvas, Size size) {
    final TextStyle style = _style(12, bold: true);
    drawText(
      canvas,
      drawingText(view.title),
      Offset(size.width / 2, size.height / 2 - 14),
      style,
      maxWidth: size.width - 16,
    );
    _paragraph(
      canvas,
      drawingText(view.note),
      Rect.fromLTWH(8, size.height / 2 - 2, size.width - 16, size.height / 2),
      _style(11),
    );
  }

  void _paragraph(Canvas canvas, String text, Rect box, TextStyle style) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: directionOf(text),
      maxLines: 4,
      ellipsis: '…',
    )..layout(maxWidth: box.width);
    tp.paint(canvas, Offset(box.left, box.top));
  }

  /// The pen a line is drawn with, in millimetres on paper, from the one table
  /// the shop drawings plot at: `SheetPen`. A heavy line is the steel or a face
  /// of concrete; a light one is a dimension or something hidden.
  double _penMm(SheetSeg s) {
    if (s.dashed || s.layer == SheetLayer.hidden) return SheetPen.dim;
    if (s.layer == SheetLayer.rebar) return SheetPen.bar;
    if (s.layer == SheetLayer.dim) return SheetPen.dim;
    if (s.layer == SheetLayer.annotation) return SheetPen.link;
    return s.strong ? SheetPen.outline : SheetPen.link;
  }

  /// A pen weight, in millimetres on paper when a sheet is given, and in
  /// pixels on a screen - where the old numbers were a screen guess and printed
  /// as hairs.
  double _stroke(double mm) {
    final DrawingScale? sheet = paper;
    final double v = sheet == null ? mm * 2.6 : sheet.strokePx(mm);
    paintedStrokePx.add(v);
    return v;
  }

  TextStyle _style(double size, {bool bold = false}) => _arabic(labelStyle)
      .copyWith(
        fontSize: size,
        fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
      );

  /// The box the view really occupies, in model millimetres.
  ///
  /// A label is measured by its own height: it is anchored at [SheetText.at] and
  /// it stands one cap height above that point, so a title anchored at the foot
  /// of the drawing reaches below the last line and has to be counted or it is
  /// cut by the card's edge.
  _Bounds _bounds(List<SheetText> marks) {
    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    void see(double x, double y) {
      minX = math.min(minX, x);
      maxX = math.max(maxX, x);
      minY = math.min(minY, y);
      maxY = math.max(maxY, y);
    }

    for (final SheetSeg s in view.segs) {
      see(s.a.x, s.a.y);
      see(s.b.x, s.b.y);
    }
    for (final SheetCircle c in view.circles) {
      see(c.centre.x - c.diaMm / 2, c.centre.y - c.diaMm / 2);
      see(c.centre.x + c.diaMm / 2, c.centre.y + c.diaMm / 2);
    }
    for (final SheetText s in marks) {
      see(s.at.x, s.at.y);
      see(s.at.x, s.at.y + s.heightMm * 1.2);
    }
    for (final SheetArrow a in view.arrows) {
      see(a.from.x, a.from.y);
      see(a.to.x, a.to.y);
    }
    for (final SheetDim d in view.dims) {
      // The offset is a distance on the model, in millimetres, and its sign is
      // which side of the measured line the dimension sits on.
      final double len = (SheetPoint(d.b.x - d.a.x, d.b.y - d.a.y)).length;
      if (len < 1e-9) continue;
      final double nx = -(d.b.y - d.a.y) / len * d.offset;
      final double ny = (d.b.x - d.a.x) / len * d.offset;
      see(d.a.x + nx, d.a.y + ny);
      see(d.b.x + nx, d.b.y + ny);
    }
    if (!minX.isFinite) return const _Bounds(0, 0, 1, 1);
    return _Bounds(minX, minY, maxX, maxY);
  }

  /// Runs a witness line from the point a dimension measures to the dimension
  /// line, and says whether that point is a real thing.
  ///
  /// [measured] is the feature - where the bar is, where the face is - and
  /// [onDimLine] is where the number sits. The witness is what joins them, and
  /// a dimension without one is a number floating beside the drawing. The
  /// measured point has to be on an entity, or within four millimetres of
  /// paper of one; further than that and the number is about something this
  /// view does not show, so it is not drawn.
  bool _witness(Canvas canvas, Offset measured, Offset onDimLine, Paint paint) {
    double best = double.infinity;
    for (final List<Offset> l in paintedLines) {
      final double d = _distanceTo(measured, l[0], l[1]);
      if (d < best) best = d;
    }
    for (final List<Offset> l in paintedWitnesses) {
      final double d = _distanceTo(measured, l[0], l[1]);
      if (d < best) best = d;
    }
    final double limit = paper == null ? 40 : paper!.px(12);
    // And the point has to be about this drawing: a dimension whose end sits
    // outside the box the solid marks occupy is measuring a shape the view does
    // not show - the SECTION's `t 150` sat at x = 1480 in a section 1100 wide.
    final Rect? solid = _solid;
    final double hair = paper == null ? 1.0 : paper!.px(2);
    // Inside the drawing, or on one of its own guide lines: a datum line the
    // geometry draws is a thing to measure from, and the run and the rise of a
    // flight are measured from the level line at the foot of the view.
    final bool onGuide = paintedWitnesses
        .any((List<Offset> l) => _distanceTo(measured, l[0], l[1]) < 1e-6);
    if (!onGuide &&
        solid != null &&
        !solid.inflate(hair).contains(measured)) {
      return false;
    }
    if (best > limit) return false;
    final Offset entity =
        best < 1e-6 ? measured : (_nearestOnLines(measured) ?? measured);
    paintedWitnesses.add(<Offset>[entity, onDimLine]);
    canvas.drawLine(entity, onDimLine, paint);
    return true;
  }

  static double _distanceTo(Offset p, Offset a, Offset b) {
    final Offset ab = b - a;
    final double len2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (len2 < 1e-9) return (p - a).distance;
    final double t =
        (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  void _dimension(
    Canvas canvas,
    SheetDim d,
    Offset Function(SheetPoint) at,
    double scale,
  ) {
    final Offset a = at(d.a);
    final Offset b = at(d.b);
    final Offset dir = b - a;
    final double len = dir.distance;
    if (len < 1e-6) return;
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke(SheetPen.dim)
      ..color = _colour(d.layer);
    // The sign of the offset is which side of the measured line the dimension
    // sits on, and it is kept: a run measured under a flight stays under it.
    final Offset n = Offset(-dir.dy / len, dir.dx / len) * d.offset;
    final Offset a2 = a + n;
    final Offset b2 = b + n;
    // A dimension is a claim about where two things are, and a builder cuts to
    // it. One that ends on empty paper is worse than a leader that does: the
    // reader follows a leader and finds nothing, but he follows a dimension and
    // cuts. So both ends have to reach something the drawing really has - on an
    // entity, or along a witness line this painter draws from the nearest
    // entity. When nothing is near enough, the dimension is not drawn at all.
    if (!_witness(canvas, a, a2, paint) || !_witness(canvas, b, b2, paint)) {
      droppedDims.add(d.text);
      return;
    }
    paintedDims.add(<Offset>[a2, b2]);
    paintedDimTargets.add(<Offset>[a, b]);
    paintedDimTexts.add(d.text);
    canvas.drawLine(a2, b2, paint);
    // A dimension ends in an arrowhead at each end, pointing at the witness it
    // measures to. The tick marks it used to end in were four pixels of cross,
    // which at print size is a smudge: a reader could not tell the dimension
    // from the line it sits on.
    final Offset unit = dir / len;
    _headAt(canvas, a2, -unit, paint);
    _headAt(canvas, b2, unit, paint);
    // A dimension whose number is two pixels is a line with no length on it.
    // The geometry keeps its paper size; this is the screen drawing the same
    // number at the smallest size that can still be read.
    _label(
      canvas,
      drawingText(d.text),
      Offset((a2.dx + b2.dx) / 2, (a2.dy + b2.dy) / 2),
      // The number is a paper size like every other label on the sheet: 42 mm
      // of model at the view's scale, floored at the smallest text a reader can
      // use. It used to carry a screen size (`9 / scale`), which is 9 mm of
      // paper at 1:50 - three and a half times the floor - so every dimension
      // number was the biggest thing on the sheet, the labels inflated the
      // view's extent, the fit chose a coarser scale to hold them, and the
      // drawing came out small on a page of white paper.
      heightMm: 42,
      scale: scale,
      align: SheetAlign.centre,
      colour: t.muted,
    );
  }

  /// A filled arrowhead whose tip is [tip], pointing along [dir].
  void _headAt(Canvas canvas, Offset tip, Offset dir, Paint paint) {
    final double head = paper == null ? 12.0 : paper!.px(2.5);
    final double half = head * 0.4;
    final Offset left = Offset(-dir.dy, dir.dx);
    final Path path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - dir.dx * head + left.dx * half,
          tip.dy - dir.dy * head + left.dy * half)
      ..lineTo(tip.dx - dir.dx * head - left.dx * half,
          tip.dy - dir.dy * head - left.dy * half)
      ..close();
    canvas.drawPath(path, Paint()..color = paint.color);
    paintedDimArrows.add(
      Rect.fromPoints(
        Offset(tip.dx - dir.dx * head + left.dx * half,
            tip.dy - dir.dy * head + left.dy * half),
        Offset(tip.dx - dir.dx * head - left.dx * half,
            tip.dy - dir.dy * head - left.dy * half),
      ).expandToInclude(Rect.fromCenter(center: tip, width: 1, height: 1)),
    );
  }

  void _arrow(Canvas canvas, Offset from, Offset to, Paint paint) {
    canvas.drawLine(from, to, paint);
    final Offset dir = to - from;
    final double len = dir.distance;
    if (len < 1e-6) return;
    final Offset u = dir / len;
    final Offset left = Offset(-u.dy, u.dx);
    // A head is a paper size: 2.5 mm long, so it reads on an A4 at 1:50 the
    // same way it reads on a phone. Seven pixels was a head at 96 dpi and a
    // thickening at 300.
    final double head = math.min(
      paper == null ? 12.0 : paper!.px(2.5),
      len * 0.5,
    );
    final double half = head * 0.4;
    final Path path = Path()
      ..moveTo(to.dx, to.dy)
      ..lineTo(to.dx - u.dx * head + left.dx * half,
          to.dy - u.dy * head + left.dy * half)
      ..lineTo(to.dx - u.dx * head - left.dx * half,
          to.dy - u.dy * head - left.dy * half)
      ..close();
    canvas.drawPath(path, Paint()..color = paint.color);
    paintedArrowHeads.add(
      Rect.fromPoints(
        Offset(to.dx - u.dx * head + left.dx * half,
            to.dy - u.dy * head + left.dy * half),
        Offset(to.dx - u.dx * head - left.dx * half,
            to.dy - u.dy * head - left.dy * half),
      ),
    );
  }

  void _label(
    Canvas canvas,
    String text,
    Offset anchor, {
    required double heightMm,
    required double scale,
    required Color colour,
    SheetAlign align = SheetAlign.left,
    bool bold = false,
    Offset? leader,
  }) {
    // A label's height is a model number, so it follows the view's scale - but
    // it is clamped to a band a reader can use. On a sheet the text is a paper
    // size and every view is drawn at one scale, so 55 mm of model is 3 mm of
    // paper. A card fits ONE view to its own box, and the step detail at 1:10
    // then draws `t 150` across a third of the card: the number that was meant
    // to be small enough to sit beside a line becomes the biggest thing on the
    // drawing. Clamped, the detail and the plan are read the same way.
    // A model height becomes a paper height through the paper's scale - and it
    // is the PAPER millimetres the sheet is sized in, so it is divided by the
    // paper's pixels per millimetre. Dividing by the model's is the same fault
    // that printed every pen at a hairline: 42 mm of model at 1:50 came out as
    // 42 mm of paper, clamped to the 6 mm ceiling, so every label on every
    // sheet was the largest text a drawing carries, the view's extent was three
    // times the drawing, and the fit answered with a coarser scale and a small
    // drawing on a page of white paper.
    final double raw = heightMm * scale;
    final DrawingScale? sheet = paper;
    // On paper the size is a millimetre with a floor; on a screen it is a
    // pixel band that can be read on a phone. The two are the same drawing.
    final double size = sheet == null
        ? raw.clamp(7.0, bold ? 15.0 : 12.0)
        : sheet.textPx(raw / sheet.paperPxPerMm);
    final TextStyle style = _style(size, bold: bold).copyWith(color: colour);
    // A dimension label that stands outside its own line runs off the sheet on
    // the section, where the drawing is wide and the label sits past its last
    // tick: `t 150` printed as `t 15`. The label is pulled back onto the canvas
    // instead of being cut by it.
    paintedTextPx.add(size);
    final TextPainter measure = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: directionOf(text),
      maxLines: 1,
    )..layout(maxWidth: _boxWidth);
    // A margin from the sheet's edge, not zero: a dimension printed against the
    // trim is a dimension the guillotine takes.
    final double edge = paper == null ? 4.0 : paper!.px(frameMarginMm);

    // The label is fitted by its own box, not by its anchor. Clamping the
    // anchor assumed a direction - `PLAN` printed with its top edge ten
    // millimetres from the trim and the rest of it off the sheet, because the
    // anchor was pulled to the margin and the text hangs above it. The box is
    // the thing that has to be inside the paper.
    final Rect box = Rect.fromLTRB(
      switch (align) {
        SheetAlign.left => anchor.dx,
        SheetAlign.centre => anchor.dx - measure.width / 2,
        SheetAlign.right => anchor.dx - measure.width,
      },
      anchor.dy - measure.height,
      switch (align) {
        SheetAlign.left => anchor.dx + measure.width,
        SheetAlign.centre => anchor.dx + measure.width / 2,
        SheetAlign.right => anchor.dx,
      },
      anchor.dy,
    );
    double shiftX = 0, shiftY = 0;
    if (box.left < edge) shiftX = edge - box.left;
    if (box.right + shiftX > _size.width - edge) {
      shiftX = _size.width - edge - box.right;
    }
    if (box.top < edge) shiftY = edge - box.top;
    final double bottomLimit =
        _drawBox.height > 0 ? _drawBox.bottom : _size.height - edge;
    if (box.bottom + shiftY > bottomLimit) {
      shiftY = bottomLimit - box.bottom;
    }
    // A label that lands on a concrete or bar line is a label the line runs
    // through - the fault that put `2.37 m` across a step line on the plan.
    // The lines are already on the canvas by the time a label is drawn, so the
    // box is moved off them: a few pixels at a time, up then down, until it is
    // clear. A label belongs beside the line, not on it.
    Rect placed = box.shift(Offset(shiftX, shiftY));
    final double h = measure.height, w = measure.width;
    // A spiral of small moves: the label keeps its anchor unless it is standing
    // on a line, and then it steps off - up first, because a dimension label
    // reads above its line, then down, then sideways. Sixteen tries, and the
    // first box that is inside the sheet and clear of every line wins.
    final List<Offset> tries = <Offset>[Offset.zero];
    for (final double k in <double>[0.7, 1.3, 1.9, 2.5, 3.4, 4.4, 5.6]) {
      tries.add(Offset(0, -h * k));
      tries.add(Offset(0, h * k));
      tries.add(Offset(-w * 0.18, -h * k));
      tries.add(Offset(w * 0.18, -h * k));
    }
    // A label on a diagonal - the slope, the bar over a crank - is crossed for
    // the whole width of its box, not just its height: clearing it takes a move
    // as big as the box is wide. The first list was heights only, which is why
    // the slope label never came off its line.
    for (final double k in <double>[0.45, 0.8, 1.15, 1.6, 2.2, 3.0]) {
      tries.add(Offset(0, -(h + w * k)));
      tries.add(Offset(0, h + w * k));
    }
    for (final Offset t in tries) {
      final Rect candidate = box.shift(Offset(shiftX + t.dx, shiftY + t.dy));
      if (candidate.top < edge || candidate.bottom > bottomLimit) continue;
      if (candidate.left < edge || candidate.right > _size.width - edge) continue;
      // A label on a line and a label on a label are the same fault seen twice:
      // at print size the text is 2.5 mm, so labels anchored in model
      // millimetres land on each other. The box has to be clear of both.
      final bool onLabel =
          paintedLabelRects.any((Rect r) => r.overlaps(candidate));
      if (!onLabel &&
          !paintedLines.any((List<Offset> l) => _crosses(candidate, l[0], l[1]))) {
        placed = candidate;
        break;
      }
    }
    // A label that is still on a line after every try is not printed there.
    //
    // The old answer was to keep it where its anchor put it and draw a leader,
    // which is how `RISER 167` came to sit along the riser it measures: a
    // leader is not a licence to print a sentence through a line. The rule is
    // the one the reader applies - no text on geometry - so the label goes to
    // the caption block, where lines are stacked and nothing sits on anything,
    // and the drawing keeps the labels it has room for.
    if (paintedLines.any((List<Offset> l) => _crosses(placed, l[0], l[1]))) {
      _unplaced.add(text);
      return;
    }
    // A label that names something it does not sit on carries a leader to it:
    // `STEP 1` stands outside the flight, and the line says which step it
    // counts. The leader comes off the label's box, not its anchor, so it
    // touches the text rather than starting in the air beside it.
    if (leader != null) {
      final Offset from = Offset(
        placed.center.dx,
        placed.center.dy < leader.dy ? placed.top : placed.bottom,
      );
      paintedLeaders.add(<Offset>[leader, from]);
      drawLeader(
        canvas,
        leader,
        placed,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke(SheetPen.dim)
          ..color = t.muted,
      );
    }
    final Offset pulled = Offset(
      placed.left + (align == SheetAlign.left
          ? 0
          : align == SheetAlign.centre
              ? measure.width / 2
              : measure.width),
      placed.bottom,
    );
    paintedLabelRects.add(placed);
    paintedLabelTexts.add(text);
    _see(placed);
    drawSheetText(
      canvas,
      text,
      pulled,
      _style(size, bold: bold).copyWith(color: colour),
      align: switch (align) {
        SheetAlign.left => Alignment.bottomLeft,
        SheetAlign.centre => Alignment.bottomCenter,
        SheetAlign.right => Alignment.bottomRight,
      },
      // The width the label may take is the width of the drawing: a caption
      // that is cut at 240 mm of a 3 m plan reads "EACH FLIGHT: 8 + 8 GOINGS,
      // 9 + 9 RI…", which is a sentence about nothing.
      maxWidth: _boxWidth,
      background: ground,
    );
  }

  /// Whether the segment a-b passes through the box.
  static bool _crosses(Rect box, Offset a, Offset b) {
    if (box.contains(a) || box.contains(b)) return true;
    final List<Offset> corners = <Offset>[
      box.topLeft,
      box.topRight,
      box.bottomRight,
      box.bottomLeft,
    ];
    for (var i = 0; i < 4; i++) {
      if (_segmentsCross(a, b, corners[i], corners[(i + 1) % 4])) return true;
    }
    return false;
  }

  static bool _segmentsCross(Offset p1, Offset p2, Offset p3, Offset p4) {
    double cross(Offset o, Offset a, Offset b) =>
        (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
    final double d1 = cross(p3, p4, p1);
    final double d2 = cross(p3, p4, p2);
    final double d3 = cross(p1, p2, p3);
    final double d4 = cross(p1, p2, p4);
    return ((d1 > 0) != (d2 > 0)) && ((d3 > 0) != (d4 > 0));
  }

  @override
  bool shouldRepaint(covariant StairViewPainter old) =>
      !identical(old.view, view) || old.t != t;
}

/// One view in a box: the card the screen puts a drawing in.
class StairViewBox extends StatelessWidget {
  const StairViewBox({
    super.key,
    required this.view,
    this.height = 260,
    this.padding = 10,
  });

  final StairView view;
  final double height;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final AppTokens t =
        Theme.of(context).extension<AppTokens>() ?? AppTokens.dark;
    final TextStyle labels = DefaultTextStyle.of(context).style;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border),
      ),
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: CustomPaint(
          painter: StairViewPainter(
            view: view,
            t: t,
            labelStyle: labels,
            ground: t.surfaceAlt,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// A box in model millimetres: the four edges of what a view occupies.
class _Bounds {
  const _Bounds(this.minX, this.minY, this.maxX, this.maxY);
  final double minX, minY, maxX, maxY;
  double get width => maxX - minX;
  double get height => maxY - minY;
}


/// The height the title block takes off the sheet, in points of paper.
///
/// One number, in one place, used by the layout and read by the test - the same
/// pattern as `minDrawingHeight`, and for the same reason. The floor was 150
/// and came down to 112 the first time a sheet did not fit; this will face the
/// same pressure the first time a sheet does not fit with it. A title block is
/// not a thing to shrink to make a drawing fit: the fields it carries are what
/// makes the sheet a shop drawing. Shrinking it is a decision, taken once,
/// with the fields still on it.
const double kTitleBlockPt = 80;

/// The air a cell keeps around the outermost mark of its view, in paper
/// millimetres.
///
/// An extent that ends exactly on its last label puts that label on the cell's
/// edge, where it reads as a label that was cut: `c 20` on the detail sat on
/// the border with nothing between it and the neighbouring view. Two
/// millimetres of paper is not a margin - the sheet's margins are the frame -
/// it is the difference between a drawing that stops and one that was cropped.
/// One millimetre, because the row has to hold it: at two, the second row came
/// to 417 mm on a 400 mm sheet, and the air would have been bought by cutting
/// the gap between cells to nothing.
const double kCellPadMm = 1;

/// The least air between two views on the sheet, in paper millimetres.
///
/// The gap came down from six to five when the second row grew by the cell's
/// own padding, and that is the same kind of move as lowering a drawing floor
/// to make a sheet fit: it works, and it leaves nothing that says how far it
/// may go. Five is the floor. A sheet that cannot hold five needs another
/// scale, not a tighter pack - two drawings five millimetres apart are two
/// drawings a reader can still tell apart.
const double kCellGapMinMm = 5;

/// The fields a shop drawing's title block carries. Not decoration: a sheet
/// with no project name, sheet number, scale, date or `n of N` is a sheet
/// nobody can file, and the field that goes missing is always the one nobody
/// tests. The test holds every one of them, so the block can get smaller but
/// cannot get emptier.
const List<String> kTitleBlockFields = <String>[
  'PROJECT',
  'SHEET',
  'SCALE',
  'DATE',
  'OF',
];

/// What the title block says. Passed in, never generated inside the painter:
/// a date the painter reads from the clock is a date no test can hold.
class SheetTitle {
  const SheetTitle({
    required this.project,
    required this.sheetNumber,
    required this.sheetCount,
    required this.date,
    required this.scales,
  });

  final String project;
  final String date, scales;

  /// Which sheet of the set this is, and how many the set has.
  ///
  /// Both come from the set, never from the sheet. A sheet that writes its own
  /// total is a sheet that lies the moment the set grows a page - `1 of 1` on
  /// the first page of a four-page set reads as complete. The painter is given
  /// the set's count; it does not count itself.
  final int sheetNumber, sheetCount;

  /// The number as it prints, and empty when there is no number to print: a
  /// sheet that has not been given one says so instead of printing `00`.
  String get sheetNumberText =>
      sheetNumber > 0 ? sheetNumber.toString().padLeft(2, '0') : '';

  /// `2 of 3`, from the set's own count.
  String get of => sheetNumber > 0 && sheetCount > 0
      ? '$sheetNumber of $sheetCount'
      : '';

  /// True when the set the sheet belongs to makes sense: a sheet numbered above
  /// the set's own count is a sheet from another set, and a count of zero is a
  /// sheet nobody counted.
  bool get setIsConsistent =>
      sheetNumber > 0 && sheetCount > 0 && sheetNumber <= sheetCount;

  /// The block's five lines, by field. The order is [kTitleBlockFields].
  Map<String, String> get fields => <String, String>{
    'PROJECT': project,
    'SHEET': sheetNumberText,
    'SCALE': scales,
    'DATE': date,
    'OF': of,
  };

  /// A field the block is missing, or null when it carries them all. The test
  /// asks this, so a smaller block is still a complete one.
  String? get missingField {
    for (final String k in kTitleBlockFields) {
      final String v = fields[k] ?? '';
      if (v.trim().isEmpty) return k;
    }
    return null;
  }
}

/// The five views composed on one sheet: the rows of [kStairSheetRows], each
/// view at its printed scale, placed by the extent its own geometry gives it.
///
/// The painter draws a view; this places views. The difference matters: a view
/// that fits itself to whatever rectangle it is handed has no scale to print,
/// and a sheet that hands each view its rectangle at its scale does.
class StairSheetPainter extends CustomPainter {
  StairSheetPainter({
    required this.sheets,
    required this.t,
    required this.title,
    this.labelStyle,
    this.marginMm = 10,
    this.gapMm = kCellGapMinMm,
    this.rows = kStairSheetRows,
    this.paperWidthMm = DrawingScale.a3WidthMm,
    this.paperHeightMm = DrawingScale.a3HeightMm,
    this.sheetScales = kStairSheetScales,
    this.fitScale = false,
  });

  /// The paper a view takes when it is on a sheet of its own.
  ///
  /// Not "the smallest page it fits on": a view fitted to a page it barely uses
  /// is a small drawing on a large sheet of white paper, which is what a pale
  /// sheet is. The page chosen is the one that prints the drawing biggest,
  /// measured as the drawing's own long side in paper millimetres, and a tie
  /// goes to the smaller page.
  ///
  /// The rule is the paper's answer, not a table's: the scale still comes from
  /// the ladder, and the page comes from which of the four A-series pages lets
  /// the finest of those scales fit.
  static StairSheetPaper paperFor(
    StairView v, {
    TextStyle? labelStyle,
    double marginMm = 10,
    double titleBlockPt = kTitleBlockPt,
  }) {
    // The page and the scale come from the one rule in `dxf/sheet_fit.dart`,
    // shared with the shop drawings' composer: two copies of a fitting rule
    // print the same drawing at two scales.
    SheetSize contentAt(PaperScale s) {
      final _Extent e = _extentOf(v, scale: s, labelStyle: labelStyle);
      return SheetSize(
        e.widthMm * s.paperPerModel + 2 * kCellPadMm,
        e.heightMm * s.paperPerModel + 2 * kCellPadMm,
      );
    }

    final SheetFit fit = choosePaper(
      contentAt,
      marginMm: marginMm,
      titleBlockMm: DrawingScale.mmOfPt(titleBlockPt),
    );
    return StairSheetPaper(
      widthMm: fit.page.widthMm,
      heightMm: fit.page.heightMm,
      scale: fit.scale,
      drawnMm: fit.drawnMm,
    );
  }

  final StairSheets sheets;
  final SheetTitle title;

  /// The dimensions the views on this sheet refused to draw, by their text.
  ///
  /// A sheet that prints without five of its numbers must say so. A reader
  /// cannot tell a drawing that has no run dimension from one whose run
  /// dimension was dropped, and the second reads as complete when it is not.
  final List<String> lostDims = <String>[];

  /// Whether this sheet may be issued.
  ///
  /// A sheet that lost a dimension is not a sheet with a footnote: it is a
  /// sheet a builder must not cut to. The small line above the title block says
  /// which numbers are missing; this says the sheet is not for issue, and a
  /// caller that exports PDFs is expected to ask it.
  bool get isIssuable => lostDims.isEmpty;

  /// The stamp the sheet carries while it is not issuable, or empty.
  String get issueStamp => lostDims.isEmpty
      ? ''
      : 'NOT FOR ISSUE  ·  ${lostDims.length} DIMENSIONS OMITTED';

  /// Every text box the sheet drew, in sheet pixels, for the test that holds
  /// two of them off each other and all of them inside the paper.
  final List<Rect> paintedTextRects = <Rect>[];

  /// The text of each box in [paintedTextRects], in the same order, so a test
  /// can name the label that failed instead of printing a coordinate.
  final List<String> paintedTexts = <String>[];

  /// Every entity line the sheet drew, in sheet pixels: what a label may not
  /// sit on.
  final List<List<Offset>> sheetLines = <List<Offset>>[];

  /// Every arrowhead the sheet drew. A direction arrow with no head in this
  /// list is a line with a word beside it.
  final List<Rect> sheetArrowHeads = <Rect>[];

  /// Every leader, from the entity it comes off to the label it points at.
  final List<List<Offset>> sheetLeaders = <List<Offset>>[];

  /// Every dimension line the sheet drew, as its two ends, and every arrowhead
  /// on one: a dimension is the line, two witnesses and two heads, and a test
  /// that reads only the line passes on a number with no dimension at all.
  final List<List<Offset>> sheetDims = <List<Offset>>[];
  final List<Rect> sheetDimArrows = <Rect>[];

  /// The line the sheet prints when it is short of numbers, or empty.
  String get omittedLine => lostDims.isEmpty
      ? ''
      : 'OMITTED - nothing to measure: ${lostDims.join('  ·  ')}';

  /// The height the title block takes, in paper millimetres, from the one
  /// constant. The test compares this to `kTitleBlockPt` so the two cannot
  /// drift apart.
  double get titleBlockMm => DrawingScale.mmOfPt(kTitleBlockPt);
  final AppTokens t;
  final TextStyle? labelStyle;
  final double marginMm, gapMm;

  /// The rows of views on this sheet, and the paper it is drawn on. One row of
  /// one view is a sheet per view: an A4 with a single view at a scale it can
  /// be read at, which is what a shop drawing is.
  final List<List<String>> rows;
  final double paperWidthMm, paperHeightMm;

  /// The scale each view prints at on this sheet.
  final Map<String, PaperScale> sheetScales;

  /// True on a sheet of one view: the scale is the finest on the ladder that
  /// fits the paper, rather than a number from a table.
  final bool fitScale;

  /// The sheet this painter is drawing onto, when it has one.
  final DrawingScale? paper = null;

  /// Where each view sits and how big it is on the paper, in paper millimetres.
  /// Exposed because the test that checks the packing reads the same numbers.
  List<StairSheetCell> layout(
    double paperWidthMm, {
    double? paperHeightMm,
  }) {
    final double paperHeight = paperHeightMm ?? this.paperHeightMm;
    final Map<String, StairView> byTitle = <String, StairView>{
      for (final StairView v in sheets.all) v.title: v,
    };
    if (gapMm < kCellGapMinMm) {
      throw StateError(
        'the gap between views is ${gapMm.toStringAsFixed(1)} mm and the floor '
        'is ${kCellGapMinMm.toStringAsFixed(1)} mm - a sheet packed tighter '
        'than this needs another scale, not a smaller gap',
      );
    }
    final List<StairSheetCell> cells = <StairSheetCell>[];
    // The block is at the foot of the sheet and the views are packed above it:
    // the title block comes out of the same paper the drawings are on, so it is
    // reserved before the rows are placed, not drawn over them afterwards.
    final double footMm = paperHeight - marginMm - titleBlockMm - gapMm;
    double y = marginMm;
    for (final List<String> row in rows) {
      double x = marginMm;
      double rowH = 0;
      for (final String name in row) {
        final StairView? found = byTitle[name];
        if (found == null) continue;
        final StairView v = found;
        final PaperScale scale = fitScale
            ? _fitScale(
                v,
                // A sheet of one view has no neighbour to keep a gap from.
                maxWidthMm: paperWidthMm -
                    2 * marginMm -
                    (rows.length > 1 ? gapMm : 0),
                maxHeightMm: footMm - marginMm,
              )
            : (sheetScales[v.title] ?? stairSheetScale(v));
        // Measured at the scale that was chosen, not at the one the table
        // wanted: a label clamped to the 2.5 mm floor is a different number of
        // model millimetres at 1:30 and at 1:50, so an extent taken at one
        // scale and multiplied by another scale's factor is a cell of the wrong
        // size - 237 mm of cell for a 190 mm row.
        final _Extent e = _extentOf(
          v,
          scale: scale,
          labelStyle: labelStyle,
        );
        final double w = e.widthMm * scale.paperPerModel + 2 * kCellPadMm;
        final double h = e.heightMm * scale.paperPerModel + 2 * kCellPadMm;
        if (x + w > paperWidthMm - marginMm + 1e-6) {
          throw StateError(
            '${v.title} does not fit the sheet at ${scale.label}: it needs '
            '${w.toStringAsFixed(1)} mm and the row has '
            '${(paperWidthMm - marginMm - x).toStringAsFixed(1)} mm left - '
            'the view takes a sheet of its own, not a smaller scale',
          );
        }
        cells.add(StairSheetCell(
          view: v,
          scale: scale,
          leftMm: x,
          topMm: y,
          widthMm: w,
          heightMm: h,
        ));
        x += w + gapMm;
        rowH = h > rowH ? h : rowH;
      }
      y += rowH + gapMm;
    }
    // One view on its own sheet is centred in the sheet's drawing area, both
    // ways. Hung from the top margin it left a band of empty paper at the foot
    // that read as a sheet somebody stopped working on; a plate on a page sits
    // in the middle of it. The drawing keeps the scale the paper gives it - the
    // centring moves the view, it does not resize it.
    if (cells.length == 1) {
      final StairSheetCell c = cells.single;
      final double frameW = paperWidthMm - 2 * marginMm;
      final double frameH = footMm - marginMm;
      cells[0] = c.movedTo(
        leftMm: marginMm + math.max(0, (frameW - c.widthMm) / 2),
        topMm: marginMm + math.max(0, (frameH - c.heightMm) / 2),
      );
    }
    // A sheet whose rows do not clear the title block is not a sheet with a
    // smaller title block: it is a sheet that needs another scale or another
    // page, and it says so here instead of printing a drawing over its own
    // title block.
    final double lowest = cells.isEmpty
        ? marginMm
        : cells.map((StairSheetCell c) => c.bottomMm).reduce(math.max);
    // The views hang from the top margin. A drawing sheet is not a poster: the
    // view sits under the top edge, its dimensions and caption under it, and
    // the notes block above the title block. Centring it vertically leaves a
    // band of empty paper over the drawing, which reads as a sheet somebody
    // forgot to finish - and it was centring that put the drawing low.
    if (lowest > footMm + 1e-6) {
      throw StateError(
        'the stair sheet does not fit: the views reach '
        '${lowest.toStringAsFixed(1)} mm and the title block starts at '
        '${footMm.toStringAsFixed(1)} mm - '
        '${(lowest - footMm).toStringAsFixed(1)} mm short',
      );
    }
    return cells;
  }

  /// The finest scale on [kPaperScaleLadder] at which the view fits the box,
  /// caption block included. The last entry is returned when none fits: a view
  /// that cannot fit its own sheet is a fault to see, not one to hide by
  /// shrinking the text.
  PaperScale _fitScale(
    StairView v, {
    required double maxWidthMm,
    required double maxHeightMm,
  }) {
    for (final PaperScale s in kPaperScaleLadder) {
      final _Extent e = _extentOf(v, scale: s, labelStyle: labelStyle);
      final double w = e.widthMm * s.paperPerModel + 2 * kCellPadMm;
      final double h = e.heightMm * s.paperPerModel + 2 * kCellPadMm;
      if (w <= maxWidthMm && h <= maxHeightMm) return s;
    }
    return kPaperScaleLadder.last;
  }

  /// The box a view needs on the sheet, in model millimetres.
  ///
  /// The same shape the painter fits itself to - lines, circles, arrows,
  /// dimensions, and the labels themselves. The first version measured the
  /// lines only, and a cell measured from its lines is a cell that is right
  /// while the label belonging to the drawing sits outside it: `DETAIL A`'s
  /// title and `WAIST` printed past the cell's edge on the first composed
  /// sheet. A label is part of the drawing, so it is part of the cell.
  /// The width the view needs at a scale, in paper millimetres, labels
  /// included. Public so a test can print the packing instead of guessing it.
  static double extentMm(StairView v, {PaperScale? scale, TextStyle? labelStyle}) =>
      _extentOf(v, scale: scale, labelStyle: labelStyle).widthMm;
  static double extentHeightMm(StairView v,
          {PaperScale? scale, TextStyle? labelStyle}) =>
      _extentOf(v, scale: scale, labelStyle: labelStyle).heightMm;

  static _Extent _extentOf(
    StairView v, {
    PaperScale? scale,
    TextStyle? labelStyle,
  }) {
    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    void see(double x, double y) {
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }

    for (final SheetSeg s in v.segs) {
      see(s.a.x, s.a.y);
      see(s.b.x, s.b.y);
    }
    for (final SheetCircle c in v.circles) {
      see(c.centre.x - c.diaMm / 2, c.centre.y - c.diaMm / 2);
      see(c.centre.x + c.diaMm / 2, c.centre.y + c.diaMm / 2);
    }
    for (final SheetArrow a in v.arrows) {
      see(a.from.x, a.from.y);
      see(a.to.x, a.to.y);
    }
    for (final SheetDim d in v.dims) {
      final double len = (SheetPoint(d.b.x - d.a.x, d.b.y - d.a.y)).length;
      if (len < 1e-9) continue;
      final double nx = -(d.b.y - d.a.y) / len * d.offset;
      final double ny = (d.b.x - d.a.x) / len * d.offset;
      see(d.a.x + nx, d.a.y + ny);
      see(d.b.x + nx, d.b.y + ny);
      // And room for the number itself: it stands at the middle of the offset
      // line and is wider than the line is long on a short dimension. Without
      // it the last character of `RISE 2.83 m` was cut by the cell's edge.
      if (scale != null) {
        // Half the number along the line, its own height across it. It used to
        // be a square of 14 mm of paper at each end of every dimension, which
        // is 28 mm of cell the drawing never got: the side view's cell was
        // 164 mm at 1:50 when its geometry was 101 mm, and the scale that fit
        // the room was a coarser one than the paper allowed.
        final double along = 8 / scale.paperPerModel;
        final double across = 3 / scale.paperPerModel;
        see(d.a.x + nx - along, d.a.y + ny - across);
        see(d.b.x + nx + along, d.b.y + ny + across);
      }
    }
    // The labels, measured at the size they actually print at.
    //
    // This used to estimate a label as six tenths of its model height per
    // character - which is a fine estimate of a label drawn at its model size
    // and a bad one of a label clamped up to the 2.5 mm floor a sheet carries.
    // On a 1:30 view the floor is 75 model millimetres, so the estimate came
    // out five times too small and the cells were laid out for text that was
    // never going to fit in them. The cell now measures the text the painter
    // will draw, with the same face and the same floor.
    for (final SheetText s in v.texts) {
      if (s.isNote) continue;
      final double paperMm = scale == null
          ? s.heightMm
          : math.max(s.heightMm * scale.paperPerModel, DrawingScale.minTextMm);
      final double modelMm =
          scale == null ? paperMm : paperMm / scale.paperPerModel;
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: s.text,
          style: _arabic(labelStyle)
              .copyWith(fontSize: paperMm, fontWeight: s.bold ? FontWeight.w800 : FontWeight.w600),
        ),
        textDirection: directionOf(drawingText(s.text)),
        maxLines: 1,
      )..layout();
      final double rawW =
          scale == null ? tp.width : tp.width / scale.paperPerModel;
      // A caption longer than the drawing is a caption that wraps when it is
      // drawn (`_label` wraps at the drawing's width), so it may not widen the
      // cell past the drawing either: measuring it unclamped made every cell as
      // wide as its longest sentence, and five views stopped fitting an A3.
      final double geom = maxX.isFinite ? maxX - minX : rawW;
      final double w = geom > 0 ? math.min(rawW, geom) : rawW;
      final double left = switch (s.align) {
        SheetAlign.left => s.at.x,
        SheetAlign.centre => s.at.x - w / 2,
        SheetAlign.right => s.at.x - w,
      };
      final double right = switch (s.align) {
        SheetAlign.left => s.at.x + w,
        SheetAlign.centre => s.at.x + w / 2,
        SheetAlign.right => s.at.x,
      };
      see(left, s.at.y - modelMm);
      see(right, s.at.y + modelMm * 0.2);
    }
    if (!minX.isFinite) return const _Extent(1, 1);
    double height = maxY - minY;
    // The notes block is part of the cell, not something that spills out of it:
    // a view whose notes are cut is a view whose notes are not on the sheet.
    if (scale != null) {
      final List<SheetText> notes =
          v.texts.where((SheetText t) => t.isNote).toList();
      if (notes.isNotEmpty) {
        final double paperW = (maxX - minX) * scale.paperPerModel;
        double band = 4;
        for (final SheetText n in notes) {
          final TextPainter tp = TextPainter(
            text: TextSpan(
              text: n.text,
              style: _arabic(labelStyle)
                  .copyWith(fontSize: DrawingScale.minTextMm),
            ),
            textDirection: directionOf(drawingText(n.text)),
            maxLines: 3,
            ellipsis: '…',
          )..layout(maxWidth: math.max(40, paperW - 26));
          band += tp.height + 1.2;
        }
        height += band / scale.paperPerModel;
      }
    }
    return _Extent(maxX - minX, height);
  }

  /// The ink a sheet is plotted in.
  ///
  /// A drawing is dark ink on white paper. The dark theme's ink is near-white,
  /// so a sheet composed with it plots as a ghost - the first composed A3 was
  /// legible on a white background only where the steel's blue showed through.
  /// The theme decides a screen; the paper decides the plot.
  AppTokens get ink => t.isDark ? AppTokens.light : t;

  @override
  void paint(Canvas canvas, Size size) {
    // The sheet is A3: the canvas is a rendering of that page at whatever
    // resolution it was given, so one millimetre of paper is this many pixels.
    final DrawingScale sheet = DrawingScale.forSheet(
      widthMm: paperWidthMm,
      px: size.width,
    );
    for (final StairSheetCell c in layout(paperWidthMm)) {
      final double px = sheet.px(c.leftMm);
      final double py = sheet.px(c.topMm);
      final double pw = sheet.px(c.widthMm);
      final double ph = sheet.px(c.heightMm);
      canvas.save();
      // The cell is a window on the sheet: a view that outgrows its cell is cut
      // here rather than printed over its neighbour.
      canvas.clipRect(Rect.fromLTWH(px, py, pw, ph));
      canvas.translate(px, py);
      final StairViewPainter view = StairViewPainter(
        view: c.view,
        t: ink,
        // The paper is white, whatever the screen's ground is: a label that
        // clears the line behind it clears it in white, and a screen's surface
        // colour on a sheet is a grey box around every number.
        ground: const Color(0xFFFFFFFF),
        labelStyle: labelStyle,
        paper: DrawingScale.onSheet(
          widthMm: c.widthMm,
          px: pw,
          scale: c.scale,
        ),
        frameMarginMm: 0,
      );
      view.paint(canvas, Size(pw, ph));
      for (var i = 0; i < view.paintedLabelRects.length; i++) {
        paintedTextRects.add(view.paintedLabelRects[i].shift(Offset(px, py)));
        paintedTexts.add(
          i < view.paintedLabelTexts.length ? view.paintedLabelTexts[i] : '',
        );
      }
      for (final List<Offset> l in view.paintedLines) {
        sheetLines.add(<Offset>[
          l[0] + Offset(px, py),
          l[1] + Offset(px, py),
        ]);
      }
      for (final Rect r in view.paintedArrowHeads) {
        sheetArrowHeads.add(r.shift(Offset(px, py)));
      }
      for (final List<Offset> d in view.paintedDims) {
        sheetDims.add(<Offset>[d[0] + Offset(px, py), d[1] + Offset(px, py)]);
      }
      for (final Rect r in view.paintedDimArrows) {
        sheetDimArrows.add(r.shift(Offset(px, py)));
      }
      for (final List<Offset> l in view.paintedLeaders) {
        sheetLeaders.add(<Offset>[
          l[0] + Offset(px, py),
          l[1] + Offset(px, py),
        ]);
      }
      for (final String dim in view.droppedDims) {
        // Once, not once per view that dropped it: the same missing number
        // named twice reads as two missing numbers.
        if (!lostDims.contains(dim)) lostDims.add(dim);
      }
      canvas.restore();
    }
    _titleBlock(canvas, sheet, size);
    _issueStamp(canvas, sheet, size);
  }

  /// A sheet that is not for issue says so across its middle, not only in a
  /// line above the title block: eight points of type at the foot of an A3 is a
  /// line a reader skips, and the reader here is a builder.
  void _issueStamp(Canvas canvas, DrawingScale sheet, Size size) {
    final String stamp = issueStamp;
    if (stamp.isEmpty) return;
    final AppTokens ink = this.ink;
    // A line of five millimetres in the margin above the title block, not a box
    // across the sheet: the stamp is there to be read, and the biggest thing on
    // a sheet should be the drawing.
    final double px = sheet.textPx(5);
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: stamp,
        style: TextStyle(
          fontSize: px,
          fontWeight: FontWeight.w700,
          color: ink.text,
          fontFamily: labelStyle?.fontFamily,
          fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final double y = sheet.px(paperHeightMm - marginMm - titleBlockMm - 2) -
        tp.height;
    tp.paint(canvas, Offset(sheet.px(marginMm), y));
    paintedTextRects.add(Rect.fromLTWH(
      sheet.px(marginMm), y, tp.width, tp.height));
  }

  /// The title block: a ruled box at the foot of the sheet, its fields on one
  /// row each, drawn with the same paper scale as everything else so its text
  /// is a millimetre size and not a screen size.
  void _titleBlock(Canvas canvas, DrawingScale sheet, Size size) {
    final double wMm = paperWidthMm - 2 * marginMm;
    final double x = sheet.px(marginMm);
    final double y = sheet.px(paperHeightMm - marginMm - titleBlockMm);
    final double w = sheet.px(wMm);
    final double h = sheet.px(titleBlockMm);
    final AppTokens ink = this.ink;
    final Paint rule = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = sheet.strokePx(SheetPen.outline)
      ..color = ink.text;
    canvas.drawRect(Rect.fromLTWH(x, y, w, h), rule);

    // The block is a table: a label column and a value column, one row per
    // field, in the order the fields are declared.
    // The scales printed are the scales used: on a fitted sheet the table in
    // the title is a placeholder, and a sheet that says 'fitted' is a sheet
    // that does not say what it is.
    final List<String> used = <String>[];
    for (final StairSheetCell c in layout(paperWidthMm)) {
      if (!used.contains(c.scale.label)) used.add(c.scale.label);
    }
    final Map<String, String> fields = <String, String>{
      ...title.fields,
      if (used.isNotEmpty) 'SCALE': used.join('  ·  '),
    };
    final List<String> keys = kTitleBlockFields;
    final double rowH = h / keys.length;
    final double labelW = w * 0.18;
    final double textPx = sheet.textPx(DrawingScale.minTextMm);
    for (var i = 0; i < keys.length; i++) {
      final double rowY = y + i * rowH;
      if (i > 0) {
        canvas.drawLine(
          Offset(x, rowY),
          Offset(x + w, rowY),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = sheet.strokePx(SheetPen.dim)
            ..color = ink.muted,
        );
      }
      drawText(
        canvas,
        keys[i],
        Offset(x + sheet.px(2), rowY + rowH - sheet.px(1.2)),
        TextStyle(
          fontSize: textPx * 0.8,
          fontWeight: FontWeight.w700,
          color: ink.muted,
          fontFamily: labelStyle?.fontFamily,
          fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
        ),
        align: Alignment.bottomLeft,
        maxWidth: labelW,
      );
      final String value = fields[keys[i]] ?? '';
      drawText(
        canvas,
        value,
        Offset(x + labelW + sheet.px(2), rowY + rowH - sheet.px(1.2)),
        TextStyle(
          fontSize: textPx,
          fontWeight: FontWeight.w700,
          color: ink.text,
          fontFamily: labelStyle?.fontFamily,
          fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
        ),
        align: Alignment.bottomLeft,
        maxWidth: w - labelW - sheet.px(4),
      );
    }
    // The numbers this sheet could not draw, named above the block: a sheet
    // that is short must read as short.
    final String omitted = omittedLine;
    if (omitted.isNotEmpty) {
      paintedTextRects.add(
        Rect.fromLTWH(x, y - sheet.px(2) - sheet.px(3), w, sheet.px(3)),
      );
      drawText(
        canvas,
        omitted,
        Offset(x, y - sheet.px(2)),
        TextStyle(
          fontSize: textPx,
          fontWeight: FontWeight.w700,
          color: ink.text,
          fontFamily: labelStyle?.fontFamily,
          fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
        ),
        align: Alignment.bottomLeft,
        maxWidth: w,
      );
    }

    // The field the block would be missing, if any: written on the sheet as a
    // gap rather than left looking complete.
    final String? missing = title.missingField;
    if (missing != null) {
      drawText(
        canvas,
        'MISSING: $missing',
        Offset(x + w - sheet.px(2), y - sheet.px(1)),
        TextStyle(fontSize: textPx, fontWeight: FontWeight.w800, color: ink.text),
        align: Alignment.bottomRight,
        maxWidth: w,
      );
    }
  }

  @override
  bool shouldRepaint(covariant StairSheetPainter old) =>
      !identical(old.sheets, sheets) || old.t != t;
}

/// One view's place on the sheet, in paper millimetres.
/// A page a view takes on its own, the scale it prints at on it, and the length
/// of the drawing that scale gives.
class StairSheetPaper {
  const StairSheetPaper({
    required this.widthMm,
    required this.heightMm,
    required this.scale,
    required this.drawnMm,
  });

  final double widthMm, heightMm;
  final PaperScale scale;

  /// The drawing's long side in paper millimetres at [scale]: the number the
  /// page was chosen by.
  final double drawnMm;

  bool get isLandscape => widthMm > heightMm;

  @override
  String toString() => '${widthMm.round()}x${heightMm.round()} at ${scale.label}';
}

class StairSheetCell {
  const StairSheetCell({
    required this.view,
    required this.scale,
    required this.leftMm,
    required this.topMm,
    required this.widthMm,
    required this.heightMm,
  });

  final StairView view;
  final PaperScale scale;
  final double leftMm, topMm, widthMm, heightMm;

  double get rightMm => leftMm + widthMm;
  double get bottomMm => topMm + heightMm;

  /// The same cell, moved on the sheet: centring a view moves it, it does not
  /// resize it, so the scale printed stays the scale drawn.
  StairSheetCell movedTo({required double leftMm, required double topMm}) =>
      StairSheetCell(
        view: view,
        scale: scale,
        leftMm: leftMm,
        topMm: topMm,
        widthMm: widthMm,
        heightMm: heightMm,
      );
}

class _Extent {
  const _Extent(this.widthMm, this.heightMm);
  final double widthMm, heightMm;
}
