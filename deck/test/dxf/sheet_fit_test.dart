import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/sheet_fit.dart';
import 'package:astruct/painters/drawing_scale.dart';

// The page a drawing goes on, and the test that keeps the rule from drifting
// back to "the page that prints it longest".
void main() {
  final ladder = <PaperScale>[
    for (final n in [1, 2, 5, 10, 20, 25, 50, 100, 200]) PaperScale(1 / n),
  ];

  test('a page that prints the drawing longer but fills it less does not win', () {
    // A drawing of 9000 x 7000 units, and the label under it is paper, so it
    // does not shrink with the scale.
    // 9000 x 7000 units: at 1:25 it is 360 x 280 and fits the A2; at 1:20 it is
    // 450 x 350, too tall for the A2 and fitting the A1.
    SheetSize contentAt(PaperScale s) => SheetSize(
      9000 * s.paperPerModel,
      7000 * s.paperPerModel + 11.5,
    );
    // A2 and A1 landscape, each less the schedule column.
    const a2 = SheetSize(524, 420);
    const a1 = SheetSize(771, 594);

    final fit = paperFor(
      contentAt,
      pages: const [a2, a1],
      marginMm: 10,
      titleBlockMm: 70,
      gapMm: 0,
      ladder: ladder,
    );

    // What each page would give on its own.
    final onA2 = sheetFrame(a2, titleBlockMm: 70, gapMm: 0);
    final onA1 = sheetFrame(a1, titleBlockMm: 70, gapMm: 0);
    final sA2 = largestScaleThatFits(contentAt, onA2, ladder: ladder)!;
    final sA1 = largestScaleThatFits(contentAt, onA1, ladder: ladder)!;
    final cA2 = contentAt(sA2);
    final cA1 = contentAt(sA1);

    // The A1 prints it longer and fills it worse: that is the case this test is
    // for, so it is asserted rather than assumed.
    expect(cA1.longSide, greaterThan(cA2.longSide),
        reason: 'the bigger page prints the drawing longer');
    expect(fillOf(cA1, onA1), lessThan(fillOf(cA2, onA2)),
        reason: 'and fills it worse: ${fillOf(cA1, onA1)} against '
            '${fillOf(cA2, onA2)}');

    // The page chosen is the one that fills, not the one that prints longest.
    expect(fit.page.widthMm, a2.widthMm);
    expect(fit.scale.label, sA2.label);
    expect(fit.fills, isTrue, reason: 'the chosen cell passes fillsFrame');
    expect(fit.cell.longSide, cA2.longSide);
  });

  test('a tie goes to the smaller page', () {
    // The same content on two pages that both fill: the smaller page is the
    // first one and keeps it.
    SheetSize contentAt(PaperScale s) => const SheetSize(300, 120);
    final fit = paperFor(
      contentAt,
      pages: const [SheetSize(420, 297), SheetSize(594, 420)],
      marginMm: 10,
      titleBlockMm: 70,
      gapMm: 0,
      ladder: ladder,
    );
    expect(fit.page.widthMm, 420);
  });

  test('fillsFrame is 70 per cent of the long side and 40 of the short', () {
    const frame = SheetSize(400, 200);
    expect(fillsFrame(const SheetSize(300, 100), frame), isTrue);
    expect(fillsFrame(const SheetSize(279, 100), frame), isFalse,
        reason: '69.75% of the long side is under the floor');
    expect(fillsFrame(const SheetSize(300, 79), frame), isFalse,
        reason: '39.5% of the short side is under the floor');
  });

  // One constraint: the smallest text on the plate prints at least kMinTextMm
  // tall. The scale and the page are chosen by it together, and a plate that had
  // to grow past the standard sizes says why.
  group('the page and the scale are chosen by the smallest ink', () {
    final ladder = <PaperScale>[
      for (final n in [1, 2, 5, 10, 20, 25, 50]) PaperScale(1 / n),
    ];

    test('a drawing whose words are large enough takes a standard page', () {
      // 6000 x 4000 units of drawing, and its smallest word is 100 units: at
      // 1:50 that word is 2.0 mm, which is exactly the floor.
      SheetSize contentAt(PaperScale s) => SheetSize(
            6000 * s.paperPerModel,
            4000 * s.paperPerModel + 12,
          );
      final fit = choosePageForInk(
        contentAt,
        smallestTextUnits: 100,
        pages: const [SheetSize(297, 210), SheetSize(420, 297)],
        titleBlockMm: 60,
        gapMm: 0,
        ladder: ladder,
      );
      expect(fit.scale.label, '1:20',
          reason: 'at 1:20 the drawing is 300 x 200 and the A2 carries it; at '
              '1:10 it is 600 x 400 and no page does');
      expect(fit.page.widthMm, 420);
      expect(fit.inkMm, greaterThanOrEqualTo(2.0 - 1e-9));
      expect(fit.enlargedForInk, isFalse);
    });

    test('words too small at the scale the page would take grow the page', () {
      // A drawing of 12000 x 8000 units whose smallest word is 40 units. At
      // 1:50 the word is 0.8 mm and the drawing fits an A3; the coarsest step
      // that clears the floor is 1:20, and at 1:20 the drawing is 600 x 400,
      // which no standard page carries.
      SheetSize contentAt(PaperScale s) => SheetSize(
            12000 * s.paperPerModel,
            8000 * s.paperPerModel + 12,
          );
      final fit = choosePageForInk(
        contentAt,
        smallestTextUnits: 40,
        pages: const [SheetSize(297, 210), SheetSize(420, 297)],
        titleBlockMm: 60,
        gapMm: 0,
        ladder: ladder,
      );
      // The coarsest step that clears the floor: 1:20 is 2.0 mm, 1:25 is 1.6.
      expect(fit.scale.label, '1:20');
      expect(fit.inkMm, greaterThanOrEqualTo(2.0 - 1e-9));
      expect(fit.enlargedForInk, isTrue,
          reason: 'the A3 would have carried this drawing at 1:50, and the words '
              'are why it does not');
      expect(fit.page.widthMm, greaterThan(420),
          reason: 'the page grew past the largest standard size');
      // The grown page carries the drawing and its block.
      expect(fit.page.widthMm, greaterThanOrEqualTo(12000 * (1 / 20)));
    });

    test('no fit ever prints a word under the floor', () {
      for (final units in [20.0, 40.0, 100.0, 240.0]) {
        SheetSize contentAt(PaperScale s) => SheetSize(
              6000 * s.paperPerModel,
              4000 * s.paperPerModel + 12,
            );
        final fit = choosePageForInk(
          contentAt,
          smallestTextUnits: units,
          pages: const [SheetSize(297, 210), SheetSize(420, 297)],
          titleBlockMm: 60,
          gapMm: 0,
          ladder: ladder,
        );
        expect(fit.inkMm, greaterThanOrEqualTo(kMinTextMm - 1e-9),
            reason: 'a word of $units units prints at ${fit.inkMm} mm');
      }
    });
  });
}
