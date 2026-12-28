// The plate: one drawing sheet, its paper, its frame, its title block and the
// bands a shop drawing is organised in.
//
// The sheet is authored in paper millimetres, 1:1, and each view on it is drawn
// at the sheet's own scale. That is the one place this file makes a choice and
// it is deliberate: a DXF carries one space (see `DxfDocument.entities`, which
// writes every entity to the model space and shows it through a paper
// viewport), so a sheet whose frame must print at paper size cannot also carry
// its views at 1:1. The views are therefore drawn scaled, every dimension on
// them prints the member's own length through `textOverride`, and the sheet
// states its scale in the title block and under each view. A draughtsman opens
// the file and sees the sheet he would plot, with true numbers on it.
//
// Paper is a property of the sheet and is never worked out from the content: a
// sheet that sizes itself to what happens to be on it changes size when a note
// gets longer, and a set of six sheets that are six different sizes is not a
// set.
import 'dart:math' as math;

import '../dxf/dxf_document.dart';
import 'arabic_shape.dart';
import 'doc_l10n.dart';

/// The paper a shop sheet is plotted on, landscape, in millimetres.
enum ShopPaper {
  a4(297, 210),
  a3(420, 297),
  a2(594, 420),
  a1(841, 594);

  const ShopPaper(this.widthMm, this.heightMm);

  final double widthMm;
  final double heightMm;

  String get label => name.toUpperCase();

  /// A3 and A4 are the sizes the deck already plots at; A2 and A1 are here
  /// because a consultancy set is often one size up and the sheet must not
  /// have to be rebuilt to print on it.
  bool get isLarge => this == a1 || this == a2;
}

/// Everything the title block prints. Nothing here is optional in the sense of
/// being allowed to print blank: [isEmpty] names what is missing, and the
/// writer refuses the sheet rather than printing a block a man cannot file.
class ShopTitleBlock {
  const ShopTitleBlock({
    required this.project,
    required this.client,
    required this.consultant,
    required this.title,
    required this.subtitle,
    required this.scale,
    required this.sheetNo,
    required this.revision,
    required this.date,
    this.drawn = 'S.E.',
    this.checked = '',
    this.approved = '',
  });

  final String project;
  final String client;
  final String consultant;
  final String title;
  final String subtitle;
  final String scale;
  final String sheetNo;
  final String revision;
  final String date;
  final String drawn;
  final String checked;
  final String approved;

  /// The same block with the number the register gives it.
  ///
  /// A plate is numbered in one place. The builder is handed the block and
  /// prints what it says; this is how the register's number reaches it without
  /// the builder ever naming itself.
  ShopTitleBlock withSheetNo(String number) => ShopTitleBlock(
    project: project,
    client: client,
    consultant: consultant,
    title: title,
    subtitle: subtitle,
    scale: scale,
    sheetNo: number,
    revision: revision,
    date: date,
    drawn: drawn,
    checked: checked,
    approved: approved,
  );

  /// The fields a title block cannot be filed without. A blank here is a sheet
  /// that gets lost, so it is an error and not a default.
  List<String> get missing => [
    if (project.trim().isEmpty) 'project',
    if (title.trim().isEmpty) 'title',
    if (sheetNo.trim().isEmpty) 'sheetNo',
    if (scale.trim().isEmpty) 'scale',
    if (revision.trim().isEmpty) 'revision',
  ];
}

/// One dimension as the sheet drew it: the two points on paper, the scale the
/// view is drawn at, and the number printed on it.
///
/// It is kept as data and not only as lines because a dimension is the one
/// mark on a drawing that can lie without anyone noticing: a 5.93 m label over
/// a line that measures 1.19 m prints a number the drawing does not carry, and
/// a man scaling off the paper finds a landing where the schedule says a run.
/// The test reads this list and checks every one of them.
class ShopDim {
  const ShopDim({
    required this.from,
    required this.to,
    required this.printedMm,
    required this.drawnMm,
    required this.scaleDenominator,
    required this.axis,
    this.at = 0,
    this.heightMm = 2.3,
  });

  /// The real length the dimension says it measures.
  final double printedMm;

  /// The length of the line drawn on the paper.
  final double drawnMm;
  final double scaleDenominator;
  final double from, to;

  /// Where the dimension line sits: a y for 'h', an x for 'v'.
  final double at;
  final double heightMm;

  /// 'h' or 'v'.
  final String axis;

  /// What the paper says the real length is: the line, read at the view's own
  /// scale. A dimension whose printed number differs from this is a drawing
  /// that cannot be scaled off, and the sheet is not issued with one.
  double get measuredFromLine => drawnMm * scaleDenominator;

  bool get agrees => (measuredFromLine - printedMm).abs() <= 0.5;
}

/// One mark on the sheet.
sealed class ShopEntity {
  const ShopEntity(this.layer);
  final String layer;
}

class ShopLine extends ShopEntity {
  const ShopLine(
    this.x1,
    this.y1,
    this.x2,
    this.y2, {
    required String layer,
    this.weightMm = 0.25,
    this.lineType,
    this.dimension = false,
    this.viewScale = 1,
  }) : super(layer);
  final double x1, y1, x2, y2;
  final double weightMm;
  final String? lineType;

  /// The scale the view this line belongs to is drawn at: its paper length
  /// times this is the member's own length. A line drawn inside a 1:10 detail
  /// on a 1:25 sheet carries 10, not 25.
  final double viewScale;

  /// True for the lines a dimension draws. The DXF writes those as a real
  /// DIMENSION entity instead, so a man who selects the dimension in AutoCAD
  /// gets the number and not two loose lines he cannot edit.
  final bool dimension;
}

class ShopPolyline extends ShopEntity {
  const ShopPolyline(
    this.points, {
    required String layer,
    this.weightMm = 0.25,
    this.closed = false,
    this.lineType,
    this.viewScale = 1,
  }) : super(layer);
  final List<DxfPoint> points;
  final double weightMm;
  final bool closed;
  final String? lineType;
  final double viewScale;
}

class ShopText extends ShopEntity {
  const ShopText(
    this.text, {
    required this.x,
    required this.y,
    required String layer,
    this.heightMm = 2.5,
    this.align = ShopAlign.left,
    this.rotationDeg = 0,
    this.bold = false,
    this.arabic = false,
    this.viewScale = 1,
  }) : super(layer);
  final String text;
  final double x, y, heightMm, rotationDeg;
  final ShopAlign align;
  final bool bold;

  /// The scale of the view this word sits in. A word is measured on the paper,
  /// never on the member, so this is only what the DXF needs to place it.
  final double viewScale;

  /// Set for a note written in Arabic: the string is already shaped and in
  /// visual order, and it prints in the Arabic face. A drawing's body stays
  /// English - it is read at the desk - and its notes are Arabic, because they
  /// are read on site.
  final bool arabic;
}

class ShopCircle extends ShopEntity {
  const ShopCircle(
    this.cx,
    this.cy,
    this.r, {
    required String layer,
    this.weightMm = 0.25,
    this.filled = false,
    this.viewScale = 1,
  }) : super(layer);
  final double cx, cy, r, weightMm;
  final bool filled;
  final double viewScale;
}

class ShopArc extends ShopEntity {
  const ShopArc(
    this.cx,
    this.cy,
    this.r, {
    required this.startDeg,
    required this.endDeg,
    required String layer,
    this.weightMm = 0.25,
    this.viewScale = 1,
  }) : super(layer);
  final double cx, cy, r, startDeg, endDeg, weightMm;
  final double viewScale;
}

class ShopSolid extends ShopEntity {
  const ShopSolid(this.a, this.b, this.c,
      {required String layer, this.d, this.viewScale = 1})
    : super(layer);
  final DxfPoint a, b, c;
  final DxfPoint? d;
  final double viewScale;
}

enum ShopAlign { left, centre, right }

/// The layers a shop sheet uses, with the colour and pen the printed set gives
/// them. Colour is meaning here, not taste: concrete is black, steel is red,
/// dimensions are thin and green, so freezing a layer is freezing a meaning.
class ShopLayers {
  const ShopLayers._();

  static const frame = 'A-SHEET-FRAME';
  static const title = 'A-SHEET-TITLE';
  static const concrete = 'A-CONC';
  static const concreteBehind = 'A-CONC-BEHIND';
  static const rebar = 'A-REBAR';
  static const barDot = 'A-BAR-DOT';
  static const dim = 'A-DIM';
  static const text = 'A-TEXT';
  static const table = 'A-TABLE';
  static const mark = 'A-MARK';
  static const centre = 'A-CENTRE';
  static const hidden = 'A-HIDDEN';

  /// name -> (AutoCAD colour index, pen width in mm)
  static const Map<String, (int, double)> all = {
    frame: (7, 0.50),
    title: (7, 0.25),
    concrete: (7, 0.35),
    concreteBehind: (8, 0.13),
    rebar: (1, 0.25),
    barDot: (1, 0.25),
    dim: (3, 0.13),
    text: (7, 0.13),
    table: (7, 0.18),
    mark: (5, 0.18),
    centre: (6, 0.09),
    hidden: (8, 0.13),
  };
}

/// A placed view: the rectangle on the paper a drawing occupies, and the scale
/// it is drawn at. The rectangle is the view's own box, so a caller can check
/// that two views do not overlap before anything is drawn.
/// The paper box an entity occupies. The fault check uses it to decide whether
/// a declared view has anything drawn inside it: a box with nothing in it is a
/// box that was moved and left behind, which is how a sheet prints a caption
/// over white paper.
(double, double, double, double)? boundsOf(ShopEntity e) {
  switch (e) {
    case ShopLine():
      return (
        math.min(e.x1, e.x2),
        math.min(e.y1, e.y2),
        (e.x1 - e.x2).abs(),
        (e.y1 - e.y2).abs(),
      );
    case ShopPolyline():
      if (e.points.isEmpty) return null;
      var x0 = e.points.first.x, x1 = x0;
      var y0 = e.points.first.y, y1 = y0;
      for (final p in e.points) {
        x0 = math.min(x0, p.x);
        x1 = math.max(x1, p.x);
        y0 = math.min(y0, p.y);
        y1 = math.max(y1, p.y);
      }
      return (x0, y0, x1 - x0, y1 - y0);
    case ShopText():
      // A word is measured from the corner it is anchored at, not from its
      // left edge: a right-aligned line grows to the left of its x and a
      // centred one either side. Measured as if every word were left-aligned,
      // a right-aligned note registers a box that runs past the frame it is
      // drawn inside - the box then lies about the paper, and every check
      // taken from it is taken from a box that is not there.
      final width = e.text.length * e.heightMm * 0.5;
      final x0 = switch (e.align) {
        ShopAlign.right => e.x - width,
        ShopAlign.centre => e.x - width / 2,
        ShopAlign.left => e.x,
      };
      return (x0, e.y, width, e.heightMm);
    case ShopCircle():
      return (e.cx - e.r, e.cy - e.r, 2 * e.r, 2 * e.r);
    case ShopArc():
      return (e.cx - e.r, e.cy - e.r, 2 * e.r, 2 * e.r);
    case ShopSolid():
      return (e.a.x, e.a.y, 0, 0);
  }
}

class ShopView {
  const ShopView({
    required this.name,
    required this.x,
    required this.y,
    required this.widthMm,
    required this.heightMm,
    required this.scaleDenominator,
    this.title,
  });

  final String name;
  final double x, y, widthMm, heightMm, scaleDenominator;
  final String? title;

  double get right => x + widthMm;
  double get top => y + heightMm;

  bool overlaps(ShopView o) =>
      x < o.right && o.x < right && y < o.top && o.y < top;

  /// The paper millimetres one real millimetre becomes inside this view.
  double get factor => 1 / scaleDenominator;
}

/// One sheet: paper, frame, title block, notes column and the marks on it.
/// A hole in the plate smaller than this is paper a drawing may leave: a 1:10
/// detail is about 40 x 25 mm, and a 160 x 20 strip between two drawings is a
/// margin.
const double emptyFieldMin = 4000;

class ShopSheet {
  ShopSheet({
    required this.paper,
    required this.block,
    this.scaleDenominator = 25,
    this.notesWidthMm = 0,
    this.notesTitle = 'GENERAL NOTES',
    this.lang = DocLang.arabic,
  }) : assert(
         block.missing.isEmpty,
         'A title block cannot print blank: ${block.missing.join(', ')}',
       ) {
    currentViewScale = scaleDenominator;
  }

  final ShopPaper paper;
  final ShopTitleBlock block;
  final double scaleDenominator;

  /// Zero means: no notes column on this sheet.
  final double notesWidthMm;
  final String notesTitle;

  /// The sheet's language. The body's labels come from the document dictionary
  /// in this language; the marks a drawing is read by - section letters, bar
  /// marks, units, the diameter sign - stay Latin in both, because an Arabic
  /// word in their place is a different mark.
  final String lang;

  /// One label in the sheet's language.
  String say(String english) {
    if (DocLang.isArabic(lang) && docArabicOf(english) == null) {
      // Loud, not silent: a key the dictionary does not carry used to come
      // back as its English, so an English sentence sat on an Arabic plate and
      // the page looked finished. It is a fault on the plate now.
      if (!untranslated.contains(english)) untranslated.add(english);
    }
    return docTr(lang, english);
  }

  /// Keys this plate reached that the dictionary has no Arabic for. Empty on a
  /// plate that says everything it draws.
  final List<String> untranslated = [];

  bool get isArabicSheet => DocLang.isArabic(lang);

  final List<ShopEntity> entities = [];
  final List<ShopView> views = [];

  /// The boxes drawn round the details, kept apart from [views] on purpose.
  ///
  /// A frame is not a drawing: it is the box a drawing lives in, so it is
  /// supposed to contain that drawing, and a check that treated the two alike
  /// would report every detail on every plate as a fault. Apart, the same check
  /// can ask the two questions a frame really raises: does one frame sit on
  /// another, and does a drawing cross a frame line. The frames used to be
  /// outside every registered box, which meant no check could see them at all.
  final List<ShopView> frames = [];
  final List<ShopDim> dims = [];

  /// The scale of the view being drawn right now. Every mark made while a view
  /// is open carries it, and the DXF multiplies by it, so a 1:10 detail and a
  /// 1:50 plan on one sheet both measure their own members. It starts at the
  /// sheet's scale, which is what a caller that never opens a view gets.
  double currentViewScale = 1;

  /// Opens a view at [scaleDenominator] (25 for 1:25). Everything drawn until
  /// the next call belongs to it.
  /// Where the marks of the open view start, and the scale they are drawn at.
  /// Both are taken when the view opens, because the scale a caller sets after
  /// the drawing is the sheet's and not the view's.
  int _viewMark = 0;
  double _viewScale = 1;

  /// The box the last view drew, measured from its marks.
  ({double x, double y, double width, double height})? lastViewBox;

  void beginView(double scaleDenominator) {
    _closeView();
    _viewScale = scaleDenominator;
    currentViewScale = scaleDenominator;
    _viewMark = entities.length;
  }

  /// Back to the sheet's own scale, for the frame, the title block and the
  /// tables: those are measured on the paper.
  void endView() {
    _closeView();
    currentViewScale = scaleDenominator;
  }

  /// Measure the view that was open: the extent of the marks it added.
  ///
  /// This is the answer to a box typed by hand beside a drawing that computes
  /// itself. The drawing is the only thing that knows where it landed, so the
  /// box is read off the drawing: the table that said 114 mm over 125.2 was a
  /// number nothing checked, and every area and overlap taken from it was taken
  /// from a box that is not on the paper.
  void _closeView() {
    if (entities.length <= _viewMark) return;
    var x0 = double.infinity, y0 = double.infinity;
    var x1 = -double.infinity, y1 = -double.infinity;
    for (var i = _viewMark; i < entities.length; i++) {
      final b = boundsOf(entities[i]);
      if (b == null) continue;
      if (b.$1 < x0) x0 = b.$1;
      if (b.$2 < y0) y0 = b.$2;
      if (b.$1 + b.$3 > x1) x1 = b.$1 + b.$3;
      if (b.$2 + b.$4 > y1) y1 = b.$2 + b.$4;
    }
    if (x1 > x0 && y1 > y0) {
      lastViewBox = (x: x0, y: y0, width: x1 - x0, height: y1 - y0);
    }
    _viewMark = entities.length;
  }

  /// Register the view that was just drawn, at the box it drew.
  ShopView? addView(String name, {String? title}) {
    _closeView();
    final scale = _viewScale;
    currentViewScale = scaleDenominator;
    final b = lastViewBox;
    if (b == null) return null;
    final v = ShopView(
      name: name,
      x: b.x,
      y: b.y,
      widthMm: b.width,
      heightMm: b.height,
      scaleDenominator: scale,
      title: title,
    );
    views.add(v);
    lastViewBox = null;
    return v;
  }

  /// Register the frame drawn round a detail, at the box it drew.
  ShopView? addFrame(String name) {
    final v = addView(name);
    if (v == null) return null;
    views.remove(v);
    frames.add(v);
    return v;
  }

  // ---- paper geometry -----------------------------------------------------
  double get w => paper.widthMm;
  double get h => paper.heightMm;

  double get outerMargin => paper.isLarge ? 15 : 10;
  double get innerMargin => paper.isLarge ? 20 : 14;

  double get frameLeft => outerMargin;
  double get frameRight => w - outerMargin;
  double get frameBottom => outerMargin;
  double get frameTop => h - outerMargin;

  double get titleWidth =>
      paper.isLarge ? 210 : (paper == ShopPaper.a3 ? 168 : 130);
  double get titleHeight =>
      paper.isLarge ? 50 : (paper == ShopPaper.a3 ? 42 : 34);

  /// The drawing field: inside the inner border, left of the notes column and
  /// above nothing but the frame. The title block sits in the bottom-right
  /// corner and is subtracted from the field's height at that side only, which
  /// is why the field is published as a rectangle and not as four numbers.
  ({double x, double y, double width, double height}) get field {
    final x = innerMargin;
    final y = innerMargin;
    final right = notesWidthMm > 0
        ? frameRight - notesWidthMm - 4
        : frameRight - 4;
    return (x: x, y: y, width: right - x, height: frameTop - 4 - y);
  }

  ({double x, double y, double width, double height}) get titleRect => (
    x: frameRight - 4 - titleWidth,
    y: innerMargin,
    width: titleWidth,
    height: titleHeight,
  );

  /// The notes column stops above the title block: a note printed over the
  /// sheet number is a note nobody reads and a sheet nobody can file.
  ({double x, double y, double width, double height}) get notesRect => (
    // The column ends inside the inner frame line: at frameRight - 4 its text
    // ran over that line and printed on the border.
    x: frameRight - 4 - notesWidthMm,
    y: innerMargin + titleHeight + 4,
    width: notesWidthMm,
    height: frameTop - 4 - innerMargin - titleHeight - 4,
  );

  /// How much of the field the placed views cover. A sheet at a quarter of its
  /// field is a sheet with white paper on it, and white paper reads as work
  /// that was not done.
  double get inkFraction {
    final f = field;
    if (f.width <= 0 || f.height <= 0) return 0;
    var area = 0.0;
    for (final v in views) {
      // The part of the block that is on the field. The notes column sits
      // outside it by design, and counting its area would report a sheet as
      // covered when the paper it covers is the margin.
      final w = math.min(v.right, f.x + f.width) - math.max(v.x, f.x);
      final h = math.min(v.top, f.y + f.height) - math.max(v.y, f.y);
      if (w > 0 && h > 0) area += w * h;
    }
    return (area / (f.width * f.height)).clamp(0.0, 1.0);
  }

  /// The rows on this plate that are a state rather than a number: an input the
  /// project does not carry, or a clause nobody has read yet.
  ///
  /// Counted apart from [faults] on purpose. A fault is a drawing that is wrong
  /// and has to be fixed; an unverified row is a drawing that is right about a
  /// missing input and has to be filled. Mixed into one list, `faults.isEmpty`
  /// would mean "nothing is missing" and the drawing would stop being checked.
  final List<({String item, String reason})> unverified =
      <({String item, String reason})>[];

  void markUnverified(String item, String reason) =>
      unverified.add((item: item, reason: reason));

  /// What is wrong with the plate before anyone looks at it.
  ///
  /// Every one of these is arithmetic, and every one of them is a sheet the
  /// reader cannot use: a box off the field, a box on the title block, a box
  /// under the notes column, two boxes on top of each other, or a box with
  /// nothing drawn in it. The last one is the one that hides: a box moved by
  /// eleven millimetres still looks like a box, and the drawing it was meant to
  /// hold is now outside it.
  /// The largest rectangle of the field with nothing drawn in it, when it is big
  /// enough to be a hole in the plate rather than the gap between two lines.
  ///
  /// Every overlap check can pass on a plate that still reads as half finished:
  /// the boxes are right, and a third of the paper between them is empty. The
  /// grid is 10 mm, the title block and the notes column are not free paper, and
  /// the threshold is [emptyFieldMin].
  ({double area, double x, double y, double w, double h})? emptyField(
    ({double x, double y, double width, double height}) f,
  ) {
    const cell = 10.0;
    final nx = (f.width / cell).floor(), ny = (f.height / cell).floor();
    if (nx <= 0 || ny <= 0) return null;
    final grid = List.generate(nx, (_) => List.filled(ny, false));
    final t = titleRect;
    final n = notesWidthMm > 0 ? notesRect : null;
    for (var i = 0; i < nx; i++) {
      for (var j = 0; j < ny; j++) {
        final x = f.x + i * cell + cell / 2;
        final y = f.y + j * cell + cell / 2;
        if (x > t.x && x < t.x + t.width && y > t.y && y < t.y + t.height) {
          grid[i][j] = true;
        }
        if (n != null &&
            x > n.x && x < n.x + n.width && y > n.y && y < n.y + n.height) {
          grid[i][j] = true;
        }
      }
    }
    for (final e in entities) {
      final b = boundsOf(e);
      if (b == null) continue;
      if (b.$3 * b.$4 > 0.5 * f.width * f.height) continue;
      final i0 = ((b.$1 - f.x) / cell).floor();
      final i1 = ((b.$1 + b.$3 - f.x) / cell).floor();
      final j0 = ((b.$2 - f.y) / cell).floor();
      final j1 = ((b.$2 + b.$4 - f.y) / cell).floor();
      for (var i = i0; i <= i1; i++) {
        for (var j = j0; j <= j1; j++) {
          if (i >= 0 && i < nx && j >= 0 && j < ny) grid[i][j] = true;
        }
      }
    }
    var best = 0.0, bx = 0, by = 0, bw = 0, bh = 0;
    for (var i = 0; i < nx; i++) {
      for (var j = 0; j < ny; j++) {
        if (grid[i][j]) continue;
        for (var w = 1; i + w <= nx; w++) {
          if (grid[i + w - 1][j]) break;
          var h = 0;
          outer:
          for (; j + h < ny; h++) {
            for (var k = 0; k < w; k++) {
              if (grid[i + k][j + h]) break outer;
            }
          }
          // A hole is a place a detail could have gone. A strip 20 mm tall is
          // the space between the last drawing and the border, not a hole: it
          // could hold nothing, so it is not counted.
          if (w * cell < 25 || h * cell < 25) continue;
          final area = w * cell * h * cell;
          if (area > best) {
            best = area;
            bx = i;
            by = j;
            bw = w;
            bh = h;
          }
        }
      }
    }
    if (best < emptyFieldMin) return null;
    return (
      area: best,
      x: f.x + bx * cell,
      y: f.y + by * cell,
      w: bw * cell,
      h: bh * cell,
    );
  }

  List<String> get faults {
    const eps = 0.01;
    final out = <String>[];
    final f = field;
    final t = titleRect;
    final n = notesWidthMm > 0 ? notesRect : null;

    bool hits(double x, double y, double w, double h, ShopView v) =>
        v.x < x + w && x < v.right && v.y < y + h && y < v.top;

    for (final v in views) {
      // The notes column is outside the field and is the notes column: it is
      // registered so a table can be caught running under it, not so it can be
      // reported as sitting under itself.
      final isNotes = v.name == 'notes';
      if (!isNotes && (v.x < f.x - eps ||
          v.y < f.y - eps ||
          v.right > f.x + f.width + eps ||
          v.top > f.y + f.height + eps)) {
        out.add('${v.name}: the box runs outside the field');
      }
      if (hits(t.x, t.y, t.width, t.height, v)) {
        out.add('${v.name}: the box sits on the title block');
      }
      if (!isNotes && n != null && hits(n.x, n.y, n.width, n.height, v)) {
        out.add('${v.name}: the box sits under the notes column');
      }
      var drawn = 0;
      for (final e in entities) {
        final b = boundsOf(e);
        if (b == null) continue;
        final cx = b.$1 + b.$3 / 2, cy = b.$2 + b.$4 / 2;
        if (cx >= v.x && cx <= v.right && cy >= v.y && cy <= v.top) drawn++;
      }
      if (drawn == 0) {
        out.add('${v.name}: the box has nothing drawn in it');
      }
    }
    for (var i = 0; i < views.length; i++) {
      for (var j = i + 1; j < views.length; j++) {
        if (views[i].overlaps(views[j])) {
          out.add('${views[i].name} overlaps ${views[j].name}');
        }
      }
    }
    // The frames, which are on the plate and used to be invisible to every
    // check here: a frame off the field, on the title block, under the notes
    // column, on another frame, or with a drawing hanging over its edge.
    for (var i = 0; i < frames.length; i++) {
      final fr = frames[i];
      if (fr.x < f.x - eps ||
          fr.y < f.y - eps ||
          fr.right > f.x + f.width + eps ||
          fr.top > f.y + f.height + eps) {
        out.add('${fr.name}: the frame runs outside the field');
      }
      if (hits(t.x, t.y, t.width, t.height, fr)) {
        out.add('${fr.name}: the frame sits on the title block');
      }
      if (n != null && hits(n.x, n.y, n.width, n.height, fr)) {
        out.add('${fr.name}: the frame sits under the notes column');
      }
      for (var j = i + 1; j < frames.length; j++) {
        if (fr.overlaps(frames[j])) {
          out.add('${fr.name} overlaps ${frames[j].name}');
        }
      }
      for (final v in views) {
        if (!v.overlaps(fr)) continue;
        final inside = v.x >= fr.x - eps &&
            v.y >= fr.y - eps &&
            v.right <= fr.right + eps &&
            v.top <= fr.top + eps;
        if (!inside) {
          out.add('${v.name} crosses the frame of ${fr.name}');
        }
      }
    }
    for (final u in untranslated) {
      out.add('no Arabic for "$u"');
    }
    // The empty paper is measured, not judged: [emptyField] is there for a plate
    // that declares how much of it it may leave. A global threshold would call a
    // notes plate half finished for being notes.
    return out;
  }

  // ---- marks --------------------------------------------------------------
  void line(
    double x1,
    double y1,
    double x2,
    double y2, {
    String layer = ShopLayers.concrete,
    double weightMm = 0.25,
    String? lineType,
    bool dimension = false,
  }) => entities.add(
    ShopLine(
      x1,
      y1,
      x2,
      y2,
      layer: layer,
      weightMm: weightMm,
      lineType: lineType,
      dimension: dimension,
      viewScale: currentViewScale,
    ),
  );

  void polyline(
    List<DxfPoint> points, {
    String layer = ShopLayers.concrete,
    double weightMm = 0.25,
    bool closed = false,
    String? lineType,
  }) => entities.add(
    ShopPolyline(
      points,
      layer: layer,
      weightMm: weightMm,
      closed: closed,
      lineType: lineType,
      viewScale: currentViewScale,
    ),
  );

  void rect(
    double x,
    double y,
    double wd,
    double ht, {
    String layer = ShopLayers.concrete,
    double weightMm = 0.25,
  }) => polyline([
    DxfPoint(x, y),
    DxfPoint(x + wd, y),
    DxfPoint(x + wd, y + ht),
    DxfPoint(x, y + ht),
  ], layer: layer, weightMm: weightMm, closed: true);

  void text(
    String s,
    double x,
    double y, {
    double heightMm = 2.5,
    ShopAlign align = ShopAlign.left,
    double rotationDeg = 0,
    String layer = ShopLayers.text,
    bool bold = false,
    bool arabic = false,
  }) {
    if (s.isEmpty) return;
    entities.add(
      ShopText(
        s,
        x: x,
        y: y,
        heightMm: heightMm,
        align: align,
        rotationDeg: rotationDeg,
        layer: layer,
        bold: bold,
        arabic: arabic,
        viewScale: currentViewScale,
      ),
    );
  }

  void dot(double x, double y, {double r = 0.45}) => entities.add(
    ShopCircle(x, y, r,
        layer: ShopLayers.barDot, filled: true, viewScale: currentViewScale),
  );

  void circle(
    double cx,
    double cy,
    double r, {
    String layer = ShopLayers.concrete,
    double weightMm = 0.25,
    bool filled = false,
  }) => entities.add(
    ShopCircle(cx, cy, r,
        layer: layer,
        weightMm: weightMm,
        filled: filled,
        viewScale: currentViewScale),
  );

  void arc(
    double cx,
    double cy,
    double r, {
    required double startDeg,
    required double endDeg,
    String layer = ShopLayers.concrete,
    double weightMm = 0.25,
  }) => entities.add(
    ShopArc(
      cx,
      cy,
      r,
      startDeg: startDeg,
      endDeg: endDeg,
      layer: layer,
      weightMm: weightMm,
      viewScale: currentViewScale,
    ),
  );

  void solid(
    DxfPoint a,
    DxfPoint b,
    DxfPoint c, {
    DxfPoint? d,
    String layer = ShopLayers.mark,
  }) => entities.add(
    ShopSolid(a, b, c, d: d, layer: layer, viewScale: currentViewScale),
  );

  /// An arrowhead with its point at (x, y), pointing along [angleDeg].
  void arrow(
    double x,
    double y,
    double angleDeg, {
    double lengthMm = 2.2,
    double halfWidthMm = 0.75,
    String layer = ShopLayers.mark,
  }) {
    final a = angleDeg * math.pi / 180;
    final ca = math.cos(a), sa = math.sin(a);
    solid(
      DxfPoint(x, y),
      DxfPoint(x - lengthMm * ca + halfWidthMm * sa,
          y - lengthMm * sa - halfWidthMm * ca),
      DxfPoint(x - lengthMm * ca - halfWidthMm * sa,
          y - lengthMm * sa + halfWidthMm * ca),
      layer: layer,
    );
  }

  // ---- furniture ----------------------------------------------------------
  void drawFrame() {
    endView();
    rect(
      frameLeft,
      frameBottom,
      frameRight - frameLeft,
      frameTop - frameBottom,
      layer: ShopLayers.frame,
      weightMm: 0.70,
    );
    rect(
      innerMargin,
      innerMargin,
      frameRight - 4 - innerMargin,
      frameTop - 4 - innerMargin,
      layer: ShopLayers.frame,
      weightMm: 0.35,
    );

    // Zone marks: columns numbered left to right, rows lettered bottom up. The
    // count follows the paper's size so a tick is never wider than 60 mm.
    final cols = math.max(4, ((frameRight - frameLeft) / 55).round());
    final rows = math.max(3, ((frameTop - frameBottom) / 55).round());
    for (var i = 0; i < cols; i++) {
      final x0 = frameLeft + (frameRight - frameLeft) * i / cols;
      final x1 = frameLeft + (frameRight - frameLeft) * (i + 1) / cols;
      final xm = (x0 + x1) / 2;
      if (i > 0) {
        line(x0, frameBottom, x0, frameBottom + 3,
            layer: ShopLayers.frame, weightMm: 0.13);
        line(x0, frameTop, x0, frameTop - 3,
            layer: ShopLayers.frame, weightMm: 0.13);
      }
      text('${i + 1}', xm, frameBottom + 1.2,
          heightMm: 2.8, align: ShopAlign.centre, layer: ShopLayers.frame);
      text('${i + 1}', xm, frameTop - 2.6,
          heightMm: 2.8, align: ShopAlign.centre, layer: ShopLayers.frame);
    }
    for (var j = 0; j < rows; j++) {
      final y0 = frameBottom + (frameTop - frameBottom) * j / rows;
      final ym = y0 + (frameTop - frameBottom) / rows / 2;
      if (j > 0) {
        line(frameLeft, y0, frameLeft + 3, y0,
            layer: ShopLayers.frame, weightMm: 0.13);
        line(frameRight, y0, frameRight - 3, y0,
            layer: ShopLayers.frame, weightMm: 0.13);
      }
      final letter = String.fromCharCode(65 + j);
      // Printed upright: a rotated letter reads as a mistake on a sheet whose
      // every other word is upright, and a renderer that cannot rotate would
      // print it across the border.
      text(letter, frameLeft + 1.4, ym,
          heightMm: 2.8, align: ShopAlign.centre, layer: ShopLayers.frame);
      text(letter, frameRight - 1.4, ym,
          heightMm: 2.8, align: ShopAlign.centre, layer: ShopLayers.frame);
    }
  }

  void drawTitleBlock() {
    endView();
    final r = titleRect;
    rect(r.x, r.y, r.width, r.height,
        layer: ShopLayers.frame, weightMm: 0.50);

    // The block is read first, so nothing in it is smaller than the smallest
    // word the drawing is allowed: the labels are 2.5 mm, and the two numbers
    // the office looks for - the sheet number and the title - are the largest
    // type on the plate. A block set at 1.6 mm is a plate nobody can file.
    const label = 2.5;
    final rowOne = r.y + r.height * 0.72; // 30.2 mm on A3
    final rowTwo = r.y + r.height * 0.38; // 16.0 mm
    line(r.x, rowOne, r.x + r.width, rowOne,
        layer: ShopLayers.frame, weightMm: 0.13);
    line(r.x, rowTwo, r.x + r.width, rowTwo,
        layer: ShopLayers.frame, weightMm: 0.13);
    final rcSplit = r.x + r.width * 0.58;
    line(rcSplit, rowTwo, rcSplit, r.y + r.height,
        layer: ShopLayers.frame, weightMm: 0.13);

    final left = r.x + 2;
    // Row one: the project and the client.
    // Three lines in 11.8 mm: the label, the project and the client, each
    // 2.5 mm or more, with the rule under them at 0.72 of the block.
    text(say('PROJECT'), left, r.y + r.height - 3.5, heightMm: label,
        layer: ShopLayers.title);
    text(block.project, left, r.y + r.height - 7.8, heightMm: 3.0,
        layer: ShopLayers.title, bold: true);
    text(block.client, left, r.y + r.height - 11.1, heightMm: label,
        layer: ShopLayers.title);

    // Row two: what the sheet is.
    text(say('DRAWING TITLE'), left, rowOne - 4.2, heightMm: label,
        layer: ShopLayers.title);
    text(block.title, left, rowOne - 9.0, heightMm: 3.6,
        layer: ShopLayers.title, bold: true);
    if (block.subtitle.isNotEmpty) {
      text(block.subtitle, left, rowOne - 13.6, heightMm: label,
          layer: ShopLayers.title);
    }

    // Row three, left: the scale and the date, side by side.
    text(say('SCALE'), left, rowTwo - 4.4, heightMm: label,
        layer: ShopLayers.title);
    text(block.scale, left, rowTwo - 9.4, heightMm: 3.0,
        layer: ShopLayers.title, bold: true);
    text(say('DATE'), left + 40, rowTwo - 4.4, heightMm: label,
        layer: ShopLayers.title);
    text(block.date, left + 40, rowTwo - 9.4, heightMm: 2.6,
        layer: ShopLayers.title);

    // Right column, top: the sheet number, its revision and the paper.
    final rc = rcSplit + 2;
    text(say('SHEET No.'), rc, r.y + r.height - 4.0, heightMm: label,
        layer: ShopLayers.title);
    text(block.sheetNo, rc, r.y + r.height - 14.0, heightMm: 6.0,
        layer: ShopLayers.title, bold: true);
    text(say('REV'), rc + 34, r.y + r.height - 4.0, heightMm: label,
        layer: ShopLayers.title);
    text(block.revision, rc + 34, r.y + r.height - 12.0, heightMm: 3.6,
        layer: ShopLayers.title, bold: true);
    text('${paper.label} - ${say('ALL DIMENSIONS IN MILLIMETRES')}', rc,
        rowOne - 6.0, heightMm: label, layer: ShopLayers.title);

    // Right column, bottom: who drew it, who checked it, who approved it.
    text(say('DRAWN'), rc, rowTwo - 4.4, heightMm: label,
        layer: ShopLayers.title);
    text(say('CHECKED'), rc + 23, rowTwo - 4.4, heightMm: label,
        layer: ShopLayers.title);
    text(say('APPROVED'), rc + 46, rowTwo - 4.4, heightMm: label,
        layer: ShopLayers.title);
    text(block.drawn, rc, rowTwo - 9.4, heightMm: 2.6,
        layer: ShopLayers.title);
    text(block.checked, rc + 23, rowTwo - 9.4, heightMm: 2.6,
        layer: ShopLayers.title);
    text(block.approved, rc + 46, rowTwo - 9.4, heightMm: 2.6,
        layer: ShopLayers.title);
  }

  /// The notes column: numbered notes down the right-hand side, wrapped to the
  /// column's own width. Returns the y it stopped at, so a sheet can tell that
  /// its notes ran off the bottom instead of discovering it on the plot.
  ///
  /// Arabic by default: the drawing's own words are English because they are
  /// read at the desk, and its notes are Arabic because they are read on site
  /// by the man pouring the concrete. Each line is wrapped and shaped before it
  /// is written - a letter takes its form from its neighbours, and a line break
  /// ends the join, so wrapping after shaping would break the words.
  double drawNotes(List<String> notes, {double? startY, bool arabic = true}) {
    endView();
    if (notesWidthMm <= 0) return innerMargin;
    final r = notesRect;
    var y = startY ?? r.y + r.height - 4;
    // The heading follows the language of the block under it: an English
    // heading over Arabic notes is two languages in one cell, and the man on
    // site reads the heading first.
    final head = arabic ? say(notesTitle) : notesTitle;
    text(head, r.x + (arabic ? r.width : 0), y,
        heightMm: 3.0, layer: ShopLayers.title, bold: true,
        align: arabic ? ShopAlign.right : ShopAlign.left, arabic: arabic);
    y -= 2.0;
    line(r.x, y, r.x + r.width, y,
        layer: ShopLayers.title, weightMm: 0.35);
    y -= 4.0;
    // The column is a block on the plate like any view: it is registered so a
    // table that runs under it, or a heading printed over one, is caught by the
    // box check instead of by an eye looking at a plot.
    beginView(scaleDenominator);
    var n = 0;
    for (final key in notes) {
      if (key.isEmpty) {
        y -= 1.6;
        continue;
      }
      // The note is a dictionary key: the sheet's language picks the sentence,
      // so an English sheet prints English notes and an Arabic sheet Arabic.
      final note = say(key);
      n++;
      if (y < r.y + 2) {
        addView('notes');
        return y; // ran off the column
      }
      final lines = arabic
          ? wrapArabic(
              note,
              maxWidth: r.width - 5.0,
              widthOf: (line) => line.length * 2.0 * 0.55,
              // Shaped by the writer, once: wrapping already shapes each line,
              // and a shaped line shaped again comes out with its letters cut
              // apart and its words back to front.
              shape: false,
            )
          : wrap(note, r.width - 4.0, 2.0);
      for (final l in lines) {
        if (y < r.y + 2) {
          addView('notes');
          return y;
        }
        // The anchor is pulled 4 mm in from the column's right edge: a shaped
        // Arabic line measures wider than the writer estimates, and right
        // aligned it then printed over the inner frame line.
        // 8 mm in, not 4: the note's number sits at the column's right edge on
        // an Arabic sheet, and a sentence that ran to the edge printed over it.
        text(l, arabic ? r.x + r.width - 8.0 : r.x + 4.0, y,
            heightMm: 2.0, arabic: arabic,
            align: arabic ? ShopAlign.right : ShopAlign.left);
        y -= 2.9;
      }
      // The number sits on the side a reader of that language starts from: the
      // right on an Arabic sheet, where the sentence begins, and the left on an
      // English one. In the gutter at the far side it was a column of numbers
      // 150 mm from the notes they numbered.
      text('$n.', arabic ? r.x + r.width - 1.0 : r.x, y + 2.9,
          heightMm: 2.0, layer: ShopLayers.text, arabic: arabic,
          align: arabic ? ShopAlign.right : ShopAlign.left);
      y -= 0.7;
    }
    addView('notes');
    return y;
  }

  // ---- dimensions ---------------------------------------------------------
  /// A horizontal dimension between two points, its line at [atY], its numbers
  /// above it. [fromY] draws the extension lines back to the geometry.
  void dimH(
    double x1,
    double x2,
    double atY, {
    String? label,
    double? fromY,
    double heightMm = 2.3,
    bool above = true,
    double? scaleDenominator,
  }) {
    final s = scaleDenominator ?? currentViewScale;
    final drawn = (x2 - x1).abs();
    final printed = label == null
        ? drawn * s
        : (double.tryParse(label) ?? drawn * s);
    dims.add(
      ShopDim(
        from: x1,
        to: x2,
        printedMm: printed,
        drawnMm: drawn,
        scaleDenominator: s,
        axis: 'h',
        at: atY,
        heightMm: heightMm,
      ),
    );
    if (fromY != null) {
      final dir = atY > fromY ? 2.0 : -2.0;
      line(x1, fromY, x1, atY + dir,
          layer: ShopLayers.dim, weightMm: 0.13, dimension: true);
      line(x2, fromY, x2, atY + dir,
          layer: ShopLayers.dim, weightMm: 0.13, dimension: true);
    }
    line(x1, atY, x2, atY,
        layer: ShopLayers.dim, weightMm: 0.13, dimension: true);
    line(x1 - 0.9, atY - 0.9, x1 + 0.9, atY + 0.9,
        layer: ShopLayers.dim, weightMm: 0.25, dimension: true);
    line(x2 - 0.9, atY - 0.9, x2 + 0.9, atY + 0.9,
        layer: ShopLayers.dim, weightMm: 0.25, dimension: true);
    // The number printed is the real length, never the length of the line on
    // the paper: a 2320 run at 1:25 is a 92.8 mm line and prints 2320.
    text(fmt(printed), (x1 + x2) / 2,
        above ? atY + 1.0 : atY - heightMm - 1.0,
        heightMm: heightMm, align: ShopAlign.centre, layer: ShopLayers.dim);
  }

  void dimV(
    double y1,
    double y2,
    double atX, {
    String? label,
    double? fromX,
    double heightMm = 2.3,
    bool left = true,
    double? scaleDenominator,
  }) {
    final s = scaleDenominator ?? currentViewScale;
    final drawn = (y2 - y1).abs();
    final printed = label == null
        ? drawn * s
        : (double.tryParse(label) ?? drawn * s);
    dims.add(
      ShopDim(
        from: y1,
        to: y2,
        printedMm: printed,
        drawnMm: drawn,
        scaleDenominator: s,
        axis: 'v',
        at: atX,
        heightMm: heightMm,
      ),
    );
    if (fromX != null) {
      final dir = atX > fromX ? 2.0 : -2.0;
      line(fromX, y1, atX + dir, y1,
          layer: ShopLayers.dim, weightMm: 0.13, dimension: true);
      line(fromX, y2, atX + dir, y2,
          layer: ShopLayers.dim, weightMm: 0.13, dimension: true);
    }
    line(atX, y1, atX, y2,
        layer: ShopLayers.dim, weightMm: 0.13, dimension: true);
    line(atX - 0.9, y1 - 0.9, atX + 0.9, y1 + 0.9,
        layer: ShopLayers.dim, weightMm: 0.25, dimension: true);
    line(atX - 0.9, y2 - 0.9, atX + 0.9, y2 + 0.9,
        layer: ShopLayers.dim, weightMm: 0.25, dimension: true);
    // Upright beside the line, not rotated along it: one orientation of text
    // on the whole sheet, so a number is read the same way wherever it sits.
    text(fmt(printed), left ? atX - 1.2 : atX + 1.2, (y1 + y2) / 2,
        heightMm: heightMm,
        align: left ? ShopAlign.right : ShopAlign.left,
        layer: ShopLayers.dim);
  }

  /// A level tag: the triangle and the level, at the point it measures.
  void levelTag(double x, double y, String level, {bool right = true}) {
    line(x - 3, y, x + 3, y, layer: ShopLayers.mark, weightMm: 0.25);
    solid(
      DxfPoint(x - 1.3, y),
      DxfPoint(x + 1.3, y),
      DxfPoint(x, y - 2.4),
    );
    text(level, right ? x + 4.4 : x - 4.4, y - 1.2, heightMm: 2.3,
        align: right ? ShopAlign.left : ShopAlign.right);
  }

  /// A section marker: the cut line and its letter at each end.
  void sectionMarker(
    double x1,
    double y1,
    double x2,
    double y2,
    String label, {
    bool arrows = true,
  }) {
    line(x1, y1, x2, y2, layer: ShopLayers.mark, weightMm: 0.35);
    for (final p in [DxfPoint(x1, y1), DxfPoint(x2, y2)]) {
      circle(p.x, p.y, 3.2, layer: ShopLayers.mark, weightMm: 0.25);
      text(label, p.x, p.y - 1.1, heightMm: 3.0, align: ShopAlign.centre,
          layer: ShopLayers.text, bold: true);
    }
    if (arrows) {
      final ang = math.atan2(y2 - y1, x2 - x1) * 180 / math.pi;
      arrow(x2, y2, ang, lengthMm: 4.0, halfWidthMm: 1.1);
      arrow(x1, y1, ang + 180, lengthMm: 4.0, halfWidthMm: 1.1);
    }
  }

  /// A leader from a point on the drawing to a label beside it.
  void leader(List<DxfPoint> points, String label,
      {ShopAlign align = ShopAlign.left, double heightMm = 2.2}) {
    if (points.length < 2) return;
    polyline(points, layer: ShopLayers.dim, weightMm: 0.13);
    dot(points.first.x, points.first.y, r: 0.5);
    final last = points.last;
    text(label, last.x, last.y + 0.8, heightMm: heightMm, align: align,
        layer: ShopLayers.dim);
  }

  // ---- tables -------------------------------------------------------------
  /// A ruled table. [cols] is (heading, width) in millimetres; [rows] are the
  /// cells. Returns the y of the table's bottom rule, so the next block can be
  /// placed under it without guessing the height.
  double table({
    required double x,
    required double yTop,
    required List<(String, double)> cols,
    required List<List<String>> rows,
    String? title,
    double rowHeight = 7.0,
    double headHeight = 9.0,
    double cellHeight = 2.0,
    /// Paper below the last row that belongs to the block, such as the verdict
    /// line under the stair data table. The registered box covers it, because
    /// the verdict is part of what the table printed.
    double footerMm = 0,
    Map<(int, int), void Function(ShopSheet sheet, double x, double y,
        double w, double h)> painters = const {},
  }) {
    endView();
    final width = cols.fold<double>(0, (a, c) => a + c.$2);
    var y = yTop;
    if (title != null) {
      text(title, x, y + 1.6, heightMm: 3.0, layer: ShopLayers.title,
          bold: true);
      y -= 3.4;
    }
    rect(x, y - headHeight, width, headHeight,
        layer: ShopLayers.table, weightMm: 0.35);
    var cx = x;
    for (final c in cols) {
      text(c.$1, cx + c.$2 / 2, y - headHeight + 2.6, heightMm: 2.5,
          align: ShopAlign.centre, layer: ShopLayers.table, bold: true);
      cx += c.$2;
      if (cx < x + width - 0.01) {
        line(cx, y - headHeight, cx, y, layer: ShopLayers.table,
            weightMm: 0.13);
      }
    }
    y -= headHeight;
    for (var r = 0; r < rows.length; r++) {
      rect(x, y - rowHeight, width, rowHeight,
          layer: ShopLayers.table, weightMm: 0.13);
      cx = x;
      for (var c = 0; c < cols.length; c++) {
        final painter = painters[(r, c)];
        if (painter != null) {
          painter(this, cx, y - rowHeight, cols[c].$2, rowHeight);
        } else {
          final value = c < rows[r].length ? rows[r][c] : '';
          text(value, cx + cols[c].$2 / 2, y - rowHeight + 2.4,
              heightMm: math.max(cellHeight, 2.0), align: ShopAlign.centre,
              layer: ShopLayers.table);
        }
        cx += cols[c].$2;
        if (cx < x + width - 0.01) {
          line(cx, y - rowHeight, cx, y, layer: ShopLayers.table,
              weightMm: 0.13);
        }
      }
      y -= rowHeight;
    }
    // The table registers the box it drew, at the size it drew it. A caller
    // that declares a table's box by hand is declaring a number the table has
    // to keep agreeing with, and it does not: the box said 114 mm over a table
    // that drew 125.2, so every area, overlap and ink figure taken from it was
    // taken from a box that is not on the paper. The table is the only thing
    // that knows how tall it is, so it is the thing that says.
    views.add(ShopView(
      name: title == null ? 'table' : 'table $title',
      x: x,
      y: y - footerMm,
      widthMm: width,
      heightMm: yTop - y + footerMm,
      scaleDenominator: 1,
    ));
    // The table is its own block: the next view measures from after it, not
    // from before it. Without this the shape key under a table carried the
    // table's rows in its box and reported an overlap that was not there.
    _viewMark = entities.length;
    return y;
  }

  // ---- output -------------------------------------------------------------
  /// The sheet as a DXF, written at the size the members are.
  ///
  /// Every coordinate is multiplied by the sheet's scale, so the file measures
  /// what the drawing says: a 2320 mm run is 2320 units between the two points
  /// a man picks in AutoCAD, not 92.8. The frame and the title block are
  /// scaled with it, so the same file plots as an A3 sheet at 1:25 with no
  /// setup - the plot scale is written into the file.
  ///
  /// A dimension is a real DIMENSION entity and not two loose lines: it
  /// measures the geometry under it, prints its own number, and can be edited.
  /// A drawing whose dimensions are lines is a drawing whose numbers nobody can
  /// check in the file.
  DxfDocument toDxf() {
    // A dimension that disagrees with its own line stops the file: a drawing
    // whose numbers cannot be measured off the paper is not issued.
    for (final d in dims) {
      if (!d.agrees) {
        throw StateError(
          'A dimension prints ${d.printedMm} mm over a line that measures '
          '${d.measuredFromLine} mm at 1:${d.scaleDenominator}.',
        );
      }
    }
    final s = scaleDenominator;
    final doc = DxfDocument(
      title: '${block.sheetNo} ${block.title} - ${block.project}',
      paperWidthMm: paper.widthMm,
      paperHeightMm: paper.heightMm,
      plotScale: s,
    );
    ShopLayers.all.forEach((name, spec) {
      doc.layer(name, spec.$1, lineWeightMm: spec.$2);
    });
    for (final e in entities) {
      switch (e) {
        case ShopLine():
          // The lines a dimension draws are replaced by the dimension itself.
          if (e.dimension) continue;
          final k = e.viewScale;
          doc.line(e.x1 * k, e.y1 * k, e.x2 * k, e.y2 * k,
              layer: e.layer, lineType: e.lineType);
        case ShopPolyline():
          doc.polyline(
            [for (final p in e.points)
              DxfPoint(p.x * e.viewScale, p.y * e.viewScale)],
            layer: e.layer,
            closed: e.closed,
          );
        case ShopText():
          doc.text(
            e.text,
            x: e.x * e.viewScale,
            y: e.y * e.viewScale,
            heightMm: e.heightMm * e.viewScale,
            layer: e.layer,
            rotationDeg: e.rotationDeg,
            align: switch (e.align) {
              ShopAlign.left => DxfAlign.left,
              ShopAlign.centre => DxfAlign.centre,
              ShopAlign.right => DxfAlign.right,
            },
          );
        case ShopCircle():
          doc.circle(e.cx * e.viewScale, e.cy * e.viewScale,
              e.r * e.viewScale, layer: e.layer);
        case ShopArc():
          doc.arc(e.cx * e.viewScale, e.cy * e.viewScale, e.r * e.viewScale,
              startDeg: e.startDeg, endDeg: e.endDeg, layer: e.layer);
        case ShopSolid():
          final k = e.viewScale;
          doc.solid(
            DxfPoint(e.a.x * k, e.a.y * k),
            DxfPoint(e.b.x * k, e.b.y * k),
            DxfPoint(e.c.x * k, e.c.y * k),
            d: e.d == null ? null : DxfPoint(e.d!.x * k, e.d!.y * k),
            layer: e.layer,
          );
      }
    }
    for (final d in dims) {
      // The dimension's own scale, not the sheet's: DIMSCALE is a property of
      // the dimension, and a detail drawn at another scale keeps its 2.3 mm
      // text on the paper it prints on.
      final ds = d.scaleDenominator;
      final height = d.heightMm * ds;
      final arrow = 0.9 * ds;
      if (d.axis == 'h') {
        doc.dimension(
          a: DxfPoint(d.from * ds, d.at * ds),
          b: DxfPoint(d.to * ds, d.at * ds),
          axis: DxfDimAxis.x,
          lineAtMm: d.at * ds,
          layer: ShopLayers.dim,
          textHeightMm: height,
          arrowMm: arrow,
        );
      } else {
        doc.dimension(
          a: DxfPoint(d.at * ds, d.from * ds),
          b: DxfPoint(d.at * ds, d.to * ds),
          axis: DxfDimAxis.y,
          lineAtMm: d.at * ds,
          layer: ShopLayers.dim,
          textHeightMm: height,
          arrowMm: arrow,
        );
      }
    }
    return doc;
  }

  /// Every word on the sheet, for a test that reads what it says.
  List<String> get words => [
    for (final e in entities)
      if (e is ShopText) e.text,
  ];
}

/// A number as a drawing prints it: whole millimetres with no trailing zeros.
String fmt(double v) {
  if ((v - v.roundToDouble()).abs() < 0.05) return v.round().toString();
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

/// Wraps a note to a width in millimetres at a text height, by counting
/// characters at 0.52 of the height - the average a sans face gives, which is
/// enough for a note that must not run off its column.
List<String> wrap(String text, double widthMm, double heightMm) {
  final maxChars = math.max(6, (widthMm / (heightMm * 0.52)).floor());
  final out = <String>[];
  var line = '';
  for (final word in text.split(RegExp(r'\s+'))) {
    if (word.isEmpty) continue;
    final candidate = line.isEmpty ? word : '$line $word';
    if (candidate.length <= maxChars) {
      line = candidate;
    } else {
      if (line.isNotEmpty) out.add(line);
      line = word;
    }
  }
  if (line.isNotEmpty) out.add(line);
  return out;
}
