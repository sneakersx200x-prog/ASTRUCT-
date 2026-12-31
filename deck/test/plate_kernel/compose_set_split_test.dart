// A plate that does not fit one sheet is split over several, and a plate that
// does fit is never split to save paper.
//
// The set used to answer with one sheet per plate or nothing at all: the stair's
// five views need more room than an A2, so `composeSet` refused the whole set
// and the screen printed no stair at all. The single-plate path had split for
// years; the set path had not.
//
// Two rules are guarded here, both written into the test rather than read from
// the code it guards:
//   1. A plate too big for the paper comes out as several sheets, numbered with
//      a letter in the order the views were given (S-01A, S-01B, ...).
//   2. A plate that fits one sheet stays one sheet, even when a smaller paper
//      would hold the same views as several smaller sheets. Fewest sheets wins;
//      the paper only breaks a tie between sets of the same size.
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

/// One rectangle with one word on it, drawn in model millimetres at [d].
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

/// A plate built at whatever scale the composer asks for: [wMm] x [hMm] each,
/// [count] of them side by side.
PlateRequest _plate(String no, double wMm, double hMm, int count) {
  // Built once at 1:20, the way a generator builds a plate: the words print at
  // 2.5 mm at that scale and smaller at every coarser one, so the composer
  // cannot shrink the plate to make it fit.
  final List<PlateView> views = <PlateView>[
    for (var i = 0; i < count; i++) _box('$no view $i', wMm, hMm, 20),
  ];
  List<PlateView> at(double d) => views;
  return PlateRequest(
    views: views,
    viewsAt: at,
    block: TitleBlock(project: 'P', title: 'T', sheetNo: no),
  );
}

void main() {
  test('a plate too big for the paper is split, and each sheet is lettered in '
      'the order the views were given', () {
    // Six 6000 x 4000 mm views at 1:20 are 300 x 200 mm each: one A2 holds none of
    // at most, and the plate as a whole holds none.
    final LayoutResult r = const LayoutEngine().composeSet(
      plates: <PlateRequest>[_plate('S-01', 6000, 4000, 6)],
      paper: const Paper(size: PaperSize.a2),
    );
    expect(r.refusals, isEmpty, reason: r.refusals.join('\n'));
    expect(r.sheets.length, greaterThan(1),
        reason: 'the plate was refused rather than split');
    for (var i = 0; i < r.sheets.length; i++) {
      final SheetLayout s = r.sheets[i];
      expect(s.sheetLabel, 'S-01${String.fromCharCode(65 + i)}',
          reason: 'sheet ${i + 1} of the split plate carries the wrong number');
      expect(s.smallestPrintedTextMm, greaterThanOrEqualTo(2.5 - 1e-6),
          reason: 'sheet ${s.sheetLabel} prints its smallest word under 2.5 mm');
      expect(s.views, isNotEmpty);
    }
    // Every view lands on exactly one sheet: nothing is dropped in the split.
    final int placed =
        r.sheets.fold<int>(0, (int n, SheetLayout s) => n + s.views.length);
    expect(placed, 6);
  });

  test('a plate that fits one sheet is not split to save paper', () {
    // Four 2000 x 1500 mm views at 1:20 are 100 x 75 mm each: they fit one A2
    // sheet with room to spare. A4 would hold one each, which is four sheets -
    // the rule says the one-sheet set wins, and the label stays unlettered.
    final LayoutResult r = const LayoutEngine().composeSet(
      plates: <PlateRequest>[_plate('S-05', 2000, 1500, 4)],
      paper: const Paper(size: PaperSize.a2),
    );
    expect(r.refusals, isEmpty, reason: r.refusals.join('\n'));
    expect(r.sheets.length, 1,
        reason: 'the plate was split although one sheet holds it');
    expect(r.sheets.single.sheetLabel, 'S-05');
  });

  test('a set of plates that each fit one sheet keeps one sheet each, in the '
      'order the set was given', () {
    final LayoutResult r = const LayoutEngine().composeSet(
      plates: <PlateRequest>[
        _plate('S-03A', 2000, 1500, 2),
        _plate('S-05', 2000, 1500, 1),
      ],
      paper: const Paper(size: PaperSize.a2),
    );
    expect(r.refusals, isEmpty, reason: r.refusals.join('\n'));
    expect(r.sheets.length, 2);
    expect(<String>[for (final s in r.sheets) s.sheetLabel], <String>[
      'S-03A',
      'S-05',
    ]);
    expect(<int>[for (final s in r.sheets) s.sheetNumber], <int>[1, 2]);
    expect(<int>[for (final s in r.sheets) s.sheetCount], <int>[2, 2]);
  });
}
