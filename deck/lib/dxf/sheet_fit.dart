// How a drawing chooses its page, and how a page chooses its scale.
//
// There were two copies of this rule in the tree - one in the stair's sheet
// painter, one in the shop drawings' composer - and two copies of a fitting
// rule drift: the same drawing prints at one scale from one and another from
// the other, and a sheet set stops agreeing with itself. The rule lives here,
// once, and both callers pass in the size of their own content.
//
// The rule has two halves, and they answer different questions:
//
//  * the PAGE is chosen by which one prints the drawing biggest, because a
//    drawing fitted to a page it barely uses is a small drawing on a large
//    sheet of white paper - which is what a pale sheet is;
//  * the SCALE is the largest step of the ladder that fits that page, because
//    a scale is a thing a man measures off, and it must be a step the trade
//    prints.
//
// Content is not one size: a label is a paper millimetre, so a view measured at
// 1:50 is not the view measured at 1:25 scaled down. Both callers therefore
// hand in a function that measures their content at a given scale.
import '../painters/drawing_scale.dart';

/// A width and a height, in paper millimetres.
class SheetSize {
  const SheetSize(this.widthMm, this.heightMm);

  final double widthMm, heightMm;

  /// A cell against the frame it sits in: [fillsFrame] is the rule, and the
  /// numbers are what a sheet is judged by.
  double get longSide => widthMm > heightMm ? widthMm : heightMm;
  double get shortSide => widthMm > heightMm ? heightMm : widthMm;

  @override
  String toString() =>
      '${widthMm.toStringAsFixed(1)}x${heightMm.toStringAsFixed(1)} mm';
}

/// The steps a sheet is allowed to print at: 1:1, 1:2, 1:5, 1:10, 1:20, 1:25,
/// 1:30, 1:40, 1:50.
///
/// Coarser than 1:50 is a site plan and finer than 1:5 is a detail enlarged for
/// a note; a stair or a slab is between them. The ladder is coarse on purpose:
/// a step a man cannot find on his scale rule is not a scale.
const List<PaperScale> kSheetScaleLadder = <PaperScale>[
  PaperScale(1 / 1),
  PaperScale(1 / 2),
  PaperScale(1 / 5),
  PaperScale(1 / 10),
  PaperScale(1 / 20),
  PaperScale(1 / 25),
  PaperScale(1 / 30),
  PaperScale(1 / 40),
  PaperScale(1 / 50),
];

/// The four pages a single drawing may take, portrait and landscape.
const List<SheetSize> kSheetPages = <SheetSize>[
  SheetSize(210, 297), // A4 portrait
  SheetSize(297, 210), // A4 landscape
  SheetSize(297, 420), // A3 portrait
  SheetSize(420, 297), // A3 landscape
];

/// The frame a page leaves for a drawing: the paper less its margins, less the
/// title block at the foot.
SheetSize sheetFrame(
  SheetSize page, {
  double marginMm = 10,
  double titleBlockMm = 0,
  double gapMm = 5,
}) =>
    SheetSize(
      page.widthMm - 2 * marginMm,
      page.heightMm - 2 * marginMm - titleBlockMm - gapMm,
    );

/// A cell fills its frame when it reaches 70 per cent of the long side and 40
/// per cent of the short one.
///
/// The floors are the numbers a rejected sheet failed: a drawing at a third of
/// its frame is a drawing a man squints at, and the sheet reads as unfinished
/// whatever the reason for it. The long side is the paper's answer, so it is
/// held tight; the short side follows the drawing's own proportions, and a
/// section is long and low on any page.
bool fillsFrame(SheetSize cell, SheetSize frame) {
  if (frame.widthMm <= 0 || frame.heightMm <= 0) return false;
  final double fx = cell.widthMm / frame.widthMm;
  final double fy = cell.heightMm / frame.heightMm;
  final double big = fx > fy ? fx : fy;
  final double small = fx > fy ? fy : fx;
  return big > 0.70 && small > 0.40;
}

/// The largest step of the ladder whose drawing fits [frame], or null when not
/// even the coarsest does - which is a drawing that needs another page, not a
/// smaller scale.
///
/// [contentAt] measures the content at a scale, in paper millimetres, because a
/// label does not shrink with the drawing.
PaperScale? largestScaleThatFits(
  SheetSize Function(PaperScale scale) contentAt,
  SheetSize frame, {
  List<PaperScale> ladder = kSheetScaleLadder,
}) {
  // Finest first: the ladder runs from 1:1 down to 1:50, so the first step that
  // fits is the largest.
  for (final PaperScale s in ladder) {
    final SheetSize c = contentAt(s);
    if (c.widthMm <= frame.widthMm + 1e-6 &&
        c.heightMm <= frame.heightMm + 1e-6) {
      return s;
    }
  }
  return null;
}

/// The floor a text prints at, in paper millimetres.
///
/// It is the one constraint the page and the scale are chosen by together: the
/// smallest word on the sheet has to be legible on the paper it is printed on,
/// and everything else - how much white is left, which standard size is nearest
/// - follows it. Two millimetres is a note read at arm's length on a site; a
/// word under it is a word a man asks somebody else to read for him.
const double kMinTextMm = 2.0;

/// A page, the scale the drawing prints at on it, and the length of the drawing
/// that scale gives.
class SheetFit {
  const SheetFit({
    required this.page,
    required this.frame,
    required this.scale,
    required this.cell,
    this.inkMm = 0,
    this.enlargedForInk = false,
  });

  final SheetSize page;
  final SheetSize frame;
  final PaperScale scale;

  /// The drawing's own size on the paper at [scale].
  final SheetSize cell;

  /// How tall the smallest text on the plate prints at [scale], in paper
  /// millimetres, and whether the page had to grow past the standard sizes to
  /// keep that above the floor.
  final double inkMm;
  final bool enlargedForInk;

  double get drawnMm => cell.longSide;
  bool get isLandscape => page.widthMm > page.heightMm;
  bool get fills => fillsFrame(cell, frame);

  @override
  String toString() => '${page.widthMm.round()}x${page.heightMm.round()} '
      'at ${scale.label}, cell $cell';
}

/// How much of its frame a cell fills: the weaker of its two sides.
///
/// The weaker side is the number, not the area and not the absolute length. A
/// drawing 3 mm longer on a page a quarter bigger is a smaller drawing on a
/// larger sheet of white paper, and the sheet reads as unfinished whatever the
/// millimetres say: measured on one stair, a page that printed it 3 mm longer
/// filled 74% x 59% where the smaller page filled 91% x 75%.
double fillOf(SheetSize cell, SheetSize frame) {
  if (frame.widthMm <= 0 || frame.heightMm <= 0) return 0;
  final double fx = cell.widthMm / frame.widthMm;
  final double fy = cell.heightMm / frame.heightMm;
  return fx < fy ? fx : fy;
}

/// The page whose cell fills it best, with the scale the drawing prints at on
/// it.
///
/// The page is chosen by fill, over every (page, scale) pair whose drawing both
/// fits the frame and passes [fillsFrame]; a tie goes to the smaller page. The
/// drawing's absolute length is not a criterion: a page that prints it longer by
/// a hair and leaves a quarter of itself white is the paler sheet.
SheetFit paperFor(
  SheetSize Function(PaperScale scale) contentAt, {
  double marginMm = 10,
  double titleBlockMm = 0,
  double gapMm = 5,
  List<SheetSize> pages = kSheetPages,
  List<PaperScale> ladder = kSheetScaleLadder,
}) {
  SheetFit? best;
  double bestFill = -1;
  SheetFit? fallback;
  double fallbackFill = -1;

  for (final SheetSize page in pages) {
    final SheetSize frame = sheetFrame(
      page,
      marginMm: marginMm,
      titleBlockMm: titleBlockMm,
      gapMm: gapMm,
    );
    if (frame.widthMm <= 20 || frame.heightMm <= 20) continue;
    final PaperScale? scale =
        largestScaleThatFits(contentAt, frame, ladder: ladder);
    if (scale == null) continue;
    final SheetSize cell = contentAt(scale);
    final double fill = fillOf(cell, frame);

    // The least pale sheet there is, kept whether or not it clears the floors:
    // a caller with a drawing no page can fill still needs a page and a scale
    // to print and to refuse on.
    if (fill > fallbackFill + 1e-9) {
      fallbackFill = fill;
      fallback = SheetFit(page: page, frame: frame, scale: scale, cell: cell);
    }
    if (!fillsFrame(cell, frame)) continue;
    // A tie goes to the smaller page, which is the first one that reached the
    // fill: pages are given smallest first.
    if (fill > bestFill + 1e-9) {
      bestFill = fill;
      best = SheetFit(page: page, frame: frame, scale: scale, cell: cell);
    }
  }
  if (best != null) return best;
  if (fallback != null) return fallback;

  // Nothing fits any page: the coarsest step on the smallest page, so the
  // caller has a scale to print and a cell to refuse on rather than a crash.
  final SheetSize page = pages.first;
  final SheetSize frame =
      sheetFrame(page, marginMm: marginMm, titleBlockMm: titleBlockMm, gapMm: gapMm);
  final PaperScale scale = ladder.last;
  return SheetFit(
    page: page,
    frame: frame,
    scale: scale,
    cell: contentAt(scale),
  );
}

/// [paperFor], under a name that cannot be shadowed by a class method of the
/// same name: the stair's sheet painter has its own `paperFor` that measures a
/// stair, and it calls this one.
SheetFit choosePaper(
  SheetSize Function(PaperScale scale) contentAt, {
  double marginMm = 10,
  double titleBlockMm = 0,
  double gapMm = 5,
  List<SheetSize> pages = kSheetPages,
  List<PaperScale> ladder = kSheetScaleLadder,
}) =>
    paperFor(
      contentAt,
      marginMm: marginMm,
      titleBlockMm: titleBlockMm,
      gapMm: gapMm,
      pages: pages,
      ladder: ladder,
    );

/// The floor a drawing may be squeezed to in a report's flow, in points.
///
/// It lives with the sheet rules because it is one: a drawing that has been
/// reduced below this is a drawing a reader cannot measure off, and the answer
/// to "it does not fit" is another sheet, not a smaller drawing. Fifteen
/// hundredths of a point of paper is not a drawing, and a writer that lowers
/// this floor to make a page fit has moved the fault into the paper.
const double kMinDrawingHeightPt = 150;

/// The page and the scale chosen by one constraint: the smallest text on the
/// plate prints at least [minTextMm] tall.
///
/// The ladder is walked from the finest step to the coarsest, because a finer
/// scale prints the ink larger, and the first step whose drawing a standard page
/// carries is the answer - the page being the smallest standard size that
/// carries it. The walk stops as soon as a step's ink falls under the floor,
/// since every coarser step prints it smaller still.
///
/// When no standard page carries any step that clears the floor, the page grows
/// to what the drawing needs at the coarsest step that does clear it. If a
/// coarser step would have fitted a standard page, the growth is the ink's doing
/// and [SheetFit.enlargedForInk] says so: the plate is bigger than a standard
/// sheet because its words had to stay legible, and the plate's report says it
/// in those words rather than leaving a reader to wonder why the sheet is odd.
///
/// [smallestTextUnits] is the smallest text on the plate in model units, which
/// is what prints as ink: a text authored at 200 units on a plate at 1:50 prints
/// at 4 mm, and the same text at 1:100 prints at 2 mm.
SheetFit choosePageForInk(
  SheetSize Function(PaperScale scale) contentAt, {
  required double smallestTextUnits,
  double minTextMm = kMinTextMm,
  double marginMm = 10,
  double titleBlockMm = 0,
  double gapMm = 5,
  List<SheetSize> pages = kSheetPages,
  List<PaperScale> ladder = kSheetScaleLadder,
}) {
  double inkAt(PaperScale s) => smallestTextUnits * s.paperPerModel;

  // The coarsest step that still clears the floor: past it the ink is too small,
  // and every step beyond it is too.
  var lastClearing = -1;
  for (var i = 0; i < ladder.length; i++) {
    if (inkAt(ladder[i]) < minTextMm - 1e-9) break;
    lastClearing = i;
  }
  if (lastClearing < 0) lastClearing = 0;

  // A step whose drawing a standard page carries, finest first.
  for (var i = 0; i <= lastClearing; i++) {
    final PaperScale scale = ladder[i];
    final SheetSize cell = contentAt(scale);
    for (final SheetSize page in pages) {
      final SheetSize frame = sheetFrame(page,
          marginMm: marginMm, titleBlockMm: titleBlockMm, gapMm: gapMm);
      if (cell.widthMm <= frame.widthMm + 1e-6 &&
          cell.heightMm <= frame.heightMm + 1e-6) {
        return SheetFit(
          page: page,
          frame: frame,
          scale: scale,
          cell: cell,
          inkMm: inkAt(scale),
        );
      }
    }
  }

  // Nothing standard carries a step that clears the floor. Would a coarser step
  // - one whose ink is under it - have fitted a page? Then the page grows
  // because of the ink, and the plate has to say so.
  var coarserFits = false;
  for (var i = lastClearing + 1; i < ladder.length; i++) {
    final SheetSize cell = contentAt(ladder[i]);
    for (final SheetSize page in pages) {
      final SheetSize frame = sheetFrame(page,
          marginMm: marginMm, titleBlockMm: titleBlockMm, gapMm: gapMm);
      if (cell.widthMm <= frame.widthMm + 1e-6 &&
          cell.heightMm <= frame.heightMm + 1e-6) {
        coarserFits = true;
        break;
      }
    }
    if (coarserFits) break;
  }

  final PaperScale scale = ladder[lastClearing];
  final SheetSize cell = contentAt(scale);
  final SheetSize grown = SheetSize(
    (cell.widthMm + 2 * marginMm).ceilToDouble(),
    (cell.heightMm + 2 * marginMm + titleBlockMm + gapMm).ceilToDouble(),
  );
  return SheetFit(
    page: grown,
    frame: sheetFrame(grown,
        marginMm: marginMm, titleBlockMm: titleBlockMm, gapMm: gapMm),
    scale: scale,
    cell: cell,
    inkMm: inkAt(scale),
    enlargedForInk: coarserFits,
  );
}
