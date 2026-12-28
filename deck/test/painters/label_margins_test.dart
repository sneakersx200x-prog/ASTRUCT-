// A dimension's number is measured, and the drawing keeps it on the paper.
//
// The two drawings whose geometry is pure Dart are checked here: the footing
// plan and the slab section. Each label's box is computed the way the page
// computes it, with the width the text really takes, and a label whose box
// leaves the paper fails. The narrow case is the one the fix exists for: a
// sheet too narrow for the number beside the line, where the number has to move
// to the other side of the line or onto it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/painters/footing_plan_geometry.dart';
import 'package:astruct/painters/slab_section_geometry.dart';
import 'package:astruct/painters/sheet_marks.dart';
import 'package:astruct/painters/sheet_text_widths.dart';

const double kEdgeMm = 3;

void expectInside(String name, double wMm, double hMm, List<SheetLabel> labels) {
  expect(labels, isNotEmpty, reason: '$name carries numbers');
  for (final SheetLabel l in labels) {
    final box = labelBoxMm(l, paperW: wMm);
    expect(box.left, greaterThanOrEqualTo(kEdgeMm),
        reason: '$name: "${l.text}" runs off the left edge');
    expect(box.left + box.width, lessThanOrEqualTo(wMm - kEdgeMm),
        reason: '$name: "${l.text}" runs off the right edge');
    expect(box.top, greaterThanOrEqualTo(kEdgeMm),
        reason: '$name: "${l.text}" runs off the top edge');
    expect(box.top + box.height, lessThanOrEqualTo(hMm - kEdgeMm),
        reason: '$name: "${l.text}" runs off the bottom edge');
  }
}

FootingPlanGeometry footing({required double paperW}) => FootingPlanGeometry.build(
      paperW: paperW,
      paperH: 150,
      sizeBM: 2650,
      sizeLM: 2700,
      columnBMm: 400,
      columnHMm: 400,
      barsB: 16,
      barsL: 16,
      coverMm: 60,
      barDiaMm: 16,
      bandWidthMm: 800,
      labelB: '2650',
      labelL: '2700',
      labelColumn: '400 × 400',
      meshB: const <(double, double, double, double)>[
        (-3000, 600, 3000, 600),
        (-3000, -600, 3000, -600),
      ],
      meshL: const <(double, double, double, double)>[
        (600, -3000, 600, 3000),
        (-600, -3000, -600, 3000),
      ],
    );

void main() {
  test('a mixed word is measured in each script\'s own face', () {
    // The decision comes from the characters: an Arabic label and a number
    // beside it are printed in two faces, and the width is the sum of the runs.
    const double size = 2.5;
    final double arabic = labelTextWidthMm('قطاع', size);
    final double latin = labelTextWidthMm(' 450 mm', size);
    final double mixed = labelTextWidthMm('قطاع 450 mm', size);
    expect(mixed, closeTo(arabic + latin, 1e-9));
    expect(arabic, closeTo(4.89, 0.01));
    expect(mixed, closeTo(14.61, 0.02));
  });

  test('an Arabic word anchored on the right ends where it was placed', () {
    // The report layer has no right-anchored alignment: a word placed by its
    // right edge is handed over as a box that starts a measured width to the
    // left of the anchor. Two words of different lengths on one anchor must
    // end on the same line - that is what tells the two apart, and it is what
    // breaks the moment a box is sized by anything but the word itself.
    const double anchorX = 100, size = 2.5;
    double widthOf(String w) => labelTextWidthMm(w, size);
    final String long = 'القطاعات الخرسانية';
    final String short = 'قطاع';
    // The anchor is the right edge now: the renderer holds it, so the engine
    // hands the label over unshifted.
    final boxLong = labelBoxMm(
      SheetLabel(long,
          x: anchorX,
          y: 50,
          sizeMm: size,
          align: SheetLabelAlign.centreRight,
          maxWidthMm: widthOf(long)),
      paperW: 200,
    );
    final boxShort = labelBoxMm(
      SheetLabel(short,
          x: anchorX,
          y: 50,
          sizeMm: size,
          align: SheetLabelAlign.centreRight,
          maxWidthMm: widthOf(short)),
      paperW: 200,
    );
    expect(boxLong.left + boxLong.width, closeTo(anchorX, 1e-9));
    expect(boxShort.left + boxShort.width, closeTo(anchorX, 1e-9));
    expect(boxLong.left, lessThan(boxShort.left),
        reason: 'the longer word starts further left on the same anchor');
    // And the box is the word: no reserved width beyond what it prints. The
    // long label is two Arabic words, and each is shaped on its own - letters
    // do not join across the space - so it measures 19.48 mm, not the 24.33 mm
    // a Helvetica default gave it.
    expect(widthOf(long), closeTo(19.48, 0.02));
    expect(widthOf(short), closeTo(4.89, 0.01));
  });

  test('the footing plan keeps its numbers on the paper', () {
    expectInside('footing plan', 120, 150, footing(paperW: 120).labels);
  });

  test('a narrow sheet moves the number rather than printing it off the edge',
      () {
    // 70 mm wide: no room for "2700" beside the line, so it goes left of it or
    // onto it. Either is a number a reader can read; off the paper is not.
    expectInside('footing plan, 70 mm', 70, 150, footing(paperW: 70).labels);
  });

  test('the slab section keeps its numbers on the paper', () {
    final SlabSectionGeometry slab = SlabSectionGeometry.build(
      paperW: 212,
      paperH: 41,
      thicknessMm: 180,
      coverMm: 25,
      barDiaMm: 12,
      spacingPosMm: 280,
      spacingNegMm: 280,
      hasTopSteel: true,
      shownMm: 1500,
      scaleDenominator: 10,
      barCallBottom: 'Ø12 @ 280 c/c',
      barCallTop: 'Ø12 @ 280 c/c',
      barFaceBottom: 'سفلي',
      barFaceTop: 'علوي',
    );
    expectInside('slab section', 212, 41, slab.labels);
  });
}
