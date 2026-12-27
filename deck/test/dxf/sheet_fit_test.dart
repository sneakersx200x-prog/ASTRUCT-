// The one fitting rule: a page is chosen for the drawing, a scale for the page.
//
// Two agents draw sheets in this package, so the rule lives in one file and
// this test holds it there. It is written on plain sizes - no stair, no slab -
// because it is arithmetic, and arithmetic that needs a drawing to explain it
// is arithmetic nobody can check.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/sheet_fit.dart';
import 'package:astruct/painters/drawing_scale.dart';

void main() {
  // A 4:3 drawing: 5000 x 3750 mm of model, with a label band that does not
  // shrink with the scale - the thing that makes contentAt a function.
  SheetSize contentAt(PaperScale s) => SheetSize(
    5000 * s.paperPerModel + 10,
    3750 * s.paperPerModel + 25,
  );

  test('the scale is the largest step that fits, and the next one up does not',
      () {
    // A frame the 1:25 drawing fits and the 1:20 one does not: 260 x 200 mm.
    // At 1:20 the drawing is 260 x 212.5 mm, and the label band's 25 mm is what
    // puts it over the frame's height - a label is a paper size and does not
    // shrink with the drawing.
    const SheetSize frame = SheetSize(260, 200);
    final PaperScale? s = largestScaleThatFits(contentAt, frame);
    expect(s, isNotNull);
    expect(s!.label, '1:25');
    final int at = kSheetScaleLadder.indexOf(s);
    expect(at, greaterThan(0));
    final SheetSize finer = contentAt(kSheetScaleLadder[at - 1]);
    expect(finer.widthMm > frame.widthMm || finer.heightMm > frame.heightMm,
        isTrue,
        reason: '${kSheetScaleLadder[at - 1].label} also fits a 260 x 200 '
            'frame, so 1:25 was not the largest scale the paper allows');
  });

  test('a drawing too big for the frame has no scale at all', () {
    // The coarsest step is 1:50; a 400 m long building does not fit an A4.
    SheetSize huge(PaperScale s) => SheetSize(400000 * s.paperPerModel, 1000);
    expect(largestScaleThatFits(huge, const SheetSize(190, 190)), isNull);
  });

  test('the page is the one that prints the drawing biggest', () {
    final SheetFit fit = paperFor(contentAt);
    // 5000 mm at 1:20 is 250 mm of paper: it fits A4 landscape's 277 mm of
    // width and not A4 portrait's 190, so the page is chosen by the drawing and
    // not by which page is smallest.
    expect(fit.page.widthMm, greaterThanOrEqualTo(297));
    expect(fit.drawnMm, greaterThan(240),
        reason: 'the drawing prints ${fit.drawnMm} mm long on ${fit}');
    // And it fills the frame it was given, by the rule's own floors.
    expect(fillsFrame(fit.cell, fit.frame), isTrue, reason: '$fit');
  });

  test('a drawing that prints the same size on two pages takes the smaller',
      () {
    // 100 x 100 mm at 1:10 is 10 mm: every page prints it at 1:1, and the tie
    // is broken towards the smaller sheet.
    SheetSize small(PaperScale s) => SheetSize(100 * s.paperPerModel + 4, 100);
    final SheetFit fit = paperFor(small);
    expect(fit.page.widthMm, 210);
    expect(fit.scale.label, '1:1');
  });

  test('the frame is the paper less its margins and its title block', () {
    const SheetSize a4 = SheetSize(210, 297);
    final SheetSize f = sheetFrame(a4, marginMm: 10, titleBlockMm: 28, gapMm: 5);
    expect(f.widthMm, 190);
    expect(f.heightMm, 297 - 20 - 28 - 5);
  });

  test('the fill rule: 70 per cent of the long side, 40 of the short', () {
    const SheetSize frame = SheetSize(200, 100);
    expect(fillsFrame(const SheetSize(150, 45), frame), isTrue); // 75%, 45%
    expect(fillsFrame(const SheetSize(120, 45), frame), isFalse); // 60%
    expect(fillsFrame(const SheetSize(150, 35), frame), isFalse); // 35%
  });
}
