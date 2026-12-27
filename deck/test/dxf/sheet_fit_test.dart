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

  test('the page is the one the drawing fills best, not the one it prints '
      'longest on', () {
    // Two pages the drawing fits and fills, where the bigger one gives a longer
    // drawing and a worse fill: 300 mm of paper at 1:1 on A4 fills 81 per cent
    // of the height; the same 300 mm on A3 fills 58. The longer drawing is not
    // the better plate - the emptier sheet is a paler sheet, and a pale sheet is
    // rejected whatever its millimetres say.
    SheetSize wide(PaperScale s) =>
        SheetSize(300 * s.paperPerModel + 6, 120 * s.paperPerModel + 6);
    final SheetFit fit = paperFor(wide);
    expect(fillsFrame(fit.cell, fit.frame), isTrue, reason: '$fit');
    // A4 portrait at 1:1: the drawing is 306 mm wide, which does not fit 190 -
    // so the page that wins is the one with the highest weaker ratio of the
    // pairs that pass, and the test prints it rather than assuming it.
    final double fx = fit.cell.widthMm / fit.frame.widthMm;
    final double fy = fit.cell.heightMm / fit.frame.heightMm;
    expect(fx > 0.70 && fy > 0.40, isTrue, reason: '$fit');
    // No page does better on its weaker side.
    for (final SheetSize page in kSheetPages) {
      final SheetSize frame = sheetFrame(page, titleBlockMm: 0);
      final PaperScale? s = largestScaleThatFits(wide, frame);
      if (s == null) continue;
      final SheetSize c = wide(s);
      final double rx = c.widthMm / frame.widthMm;
      final double ry = c.heightMm / frame.heightMm;
      final double worse = rx < ry ? rx : ry;
      if (rx > 0.70 && ry > 0.40) {
        expect(worse, lessThanOrEqualTo((fx < fy ? fx : fy) + 1e-9),
            reason: '${page.widthMm}x${page.heightMm} at ${s.label} fills '
                '${(worse * 100).round()}% of its weaker side, and the chosen '
                'page fills ${((fx < fy ? fx : fy) * 100).round()}%');
      }
    }
  });

  test('a drawing that fills two pages equally takes the smaller', () {
    // 150 mm at 1:1 fills 81 per cent of an A4 frame and 39 of an A3 one, so the
    // A4 wins on the ratio as well as on the size - and a drawing that filled
    // both the same would still go on the A4.
    SheetSize small(PaperScale s) => SheetSize(150 * s.paperPerModel + 4, 150);
    final SheetFit fit = paperFor(small, titleBlockMm: 28);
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
