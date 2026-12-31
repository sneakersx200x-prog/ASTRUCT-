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
          Txt(
            id: Ids.next('t'),
            layer: LayerCatalog.text,
            text: 'PAD',
            at: Pt(wMm / 2, hMm / 2),
            heightMm: 2.5 * d,
          ),
        ],
      ),
      minScaleDenominator: 20,
      maxScaleDenominator: 20,
    );

const TitleBlock _block = TitleBlock(project: 'P', title: 'T', sheetNo: 'S-03A');

void main() {
  // The orientation is the caller's instruction, and a search that was meant to
  // run when he gave none must not overwrite it: a plate asked for on portrait
  // paper and handed back landscape had its own answer dropped.
  test('a plate asked for on portrait paper comes back portrait', () {
    final LayoutResult r = const LayoutEngine().compose(
      views: <PlateView>[_box('A PAD', 1500, 1500, 20)],
      paper: const Paper(size: PaperSize.a2, landscape: false),
      block: _block,
    );
    expect(r.ok, isTrue, reason: r.refusals.join('; '));
    final SheetLayout s = r.sheets.first;
    expect(s.paper.landscape, isFalse);
    expect(s.paper.isLandscape, isFalse);
    expect(s.paper.widthMm, lessThan(s.paper.heightMm),
        reason: 'portrait paper is taller than it is wide');
  });

  test('a plate asked for on landscape paper comes back landscape', () {
    final LayoutResult r = const LayoutEngine().compose(
      views: <PlateView>[_box('A PAD', 1500, 1500, 20)],
      paper: const Paper(size: PaperSize.a2, landscape: true),
      block: _block,
    );
    expect(r.ok, isTrue, reason: r.refusals.join('; '));
    expect(r.sheets.first.paper.isLandscape, isTrue);
    expect(r.sheets.first.paper.widthMm,
        greaterThan(r.sheets.first.paper.heightMm));
  });

  // And when nobody said, both are still open: the composer's search is the
  // thing that fills the gap, and only that gap.
  test('a plate with no stated orientation is still laid out either way', () {
    final LayoutResult r = const LayoutEngine().compose(
      views: <PlateView>[_box('A PAD', 1500, 1500, 20)],
      paper: const Paper(size: PaperSize.a2),
      block: _block,
    );
    expect(r.ok, isTrue, reason: r.refusals.join('; '));
    expect(r.sheets.first.paper.landscape, isNotNull,
        reason: 'the sheet it returns has to be one of the two');
  });

  // A plate with nothing to draw still gets a sheet: a set with a hole in it
  // reads as finished. Fixed A4 portrait and a dash, because there is no
  // geometry to measure a paper or a scale against.
  test('a plate whose views were all refused gets one fixed A4 portrait sheet',
      () {
    final LayoutResult r = const LayoutEngine().compose(
      views: const <PlateView>[],
      paper: const Paper(size: PaperSize.a1),
      block: _block,
    );
    expect(r.ok, isFalse);
    expect(r.sheets.length, 1);
    final SheetLayout s = r.sheets.first;
    expect(s.paper.size, PaperSize.a4);
    expect(s.paper.landscape, isFalse);
    expect(s.scaleLabel, '-');
    expect(s.block.scale, '-');
    expect(s.refusals, isNotEmpty);
  });
}
