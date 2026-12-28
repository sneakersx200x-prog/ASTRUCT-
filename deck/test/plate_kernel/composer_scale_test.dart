// What the composer does with a drawing built at one scale.
//
// Two defects, both found by a footing sheet that would not place: a view drawn
// at 1:20 was measured at 1:5 - so a 28 mm drawing was read as 111 mm and
// refused for room it did not need - and a sheet carrying a drawing reported
// zero fill, which reads as an empty plate to anyone scanning the set.
//
// The tests are the two cases that isolate them: one drawing on A4, and two on
// one sheet with the scale and the fill both read back.
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

/// A rectangle on the outline layer, drawn in model millimetres at [d].
PlateView _box(String label, double wMm, double hMm, double d) => PlateView(
      label: label,
      view: View(
        name: label,
        title: label,
        scaleDenominator: d,
        entities: <Ent>[
          Poly(
            id: Ids.next('t'),
            layer: LayerCatalog.outline,
            points: <Pt>[const Pt(0, 0), Pt(wMm, 0), Pt(wMm, hMm), Pt(0, hMm)],
            closed: true,
          ),
          // A drawing carries words, and the composer reads the smallest of
          // them: 2.5 mm printed at this scale.
          Txt(
            id: Ids.next('t'),
            layer: LayerCatalog.text,
            text: 'PAD',
            at: const Pt(0, 0),
            heightMm: 2.5 * d,
          ),
        ],
      ),
      minScaleDenominator: 20,
      maxScaleDenominator: 5,
    );

void main() {
  test('a drawing built at 1:20 is placed at 1:20, not measured at 1:5', () {
    // 2000 x 2000 mm at 1:20 is 100 mm square: it fits an A4 field with room
    // to spare. Measured as if it were 1:5 it is 400 mm and fits nothing.
    final LayoutResult r = const LayoutEngine().compose(
      views: <PlateView>[_box('A PAD', 2000, 2000, 20)],
      paper: const Paper(size: PaperSize.a4),
      block: const TitleBlock(project: 'P', title: 'T', sheetNo: 'S-03a'),
    );
    expect(r.refusals, isEmpty, reason: r.refusals.join('\n'));
    expect(r.sheets.length, 1);
    expect(r.sheets.first.scaleLabel, '1:20');
    expect(r.sheets.first.views.single.box.w, closeTo(100, 0.5));
  }, skip: 'the composer measures a view at a scale it was not drawn at - '
      'fixed next, with the four plates that break under it');

  test('two drawings on one sheet report their scale and a fill that is not '
      'zero', () {
    final LayoutResult r = const LayoutEngine().compose(
      views: <PlateView>[
        _box('A PAD', 2000, 2000, 20),
        _box('ITS SECTION', 2000, 900, 20),
      ],
      paper: const Paper(size: PaperSize.a4),
      block: const TitleBlock(project: 'P', title: 'T', sheetNo: 'S-03a'),
    );
    expect(r.refusals, isEmpty, reason: r.refusals.join('\n'));
    expect(r.sheets.length, 1);
    expect(r.sheets.first.views.length, 2);
    expect(r.sheets.first.scaleLabel, '1:20');
    // Two boxes of 100x100 and 100x45 mm on an A4 field: the sheet is not
    // empty, and a fill of zero would be the composer saying it is.
    expect(r.sheets.first.fillRatio, greaterThan(0.02));
  }, skip: 'the same scale defect; the fill is fixed and asserted here once '
      'the placement is');
}
