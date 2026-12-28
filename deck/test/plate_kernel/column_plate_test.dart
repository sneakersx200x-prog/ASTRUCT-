// The column plate, tested on the drawing it produces.
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

const col = ColumnPlateInput(
  mark: 'C1',
  widthMm: 400,
  depthMm: 600,
  coverMm: 40,
  storeyHeightMm: 3200,
  bars: <ColumnBarSet>[ColumnBarSet(mark: '1', diameterMm: 20, count: 8)],
  tieDiameterMm: 8,
  tieSpacingMm: 200,
  tieLegs: 3,
);

void main() {
  const plate = ColumnPlate(input: col, scaleDenominator: 20);
  final views = plate.views();

  test('the section draws one dot per bar of the cage', () {
    final sec = views.firstWhere((v) => v.label.contains('SECTION'));
    final dots = sec.view.entities.whereType<CircleE>().toList();
    expect(dots.length, col.bars.fold<int>(0, (a, b) => a + b.count));
  });

  test('every bar sits inside the cage, a cover in', () {
    final sec = views.firstWhere((v) => v.label.contains('SECTION'));
    for (final d in sec.view.entities.whereType<CircleE>()) {
      expect(d.center.x, greaterThanOrEqualTo(col.coverMm));
      expect(d.center.x, lessThanOrEqualTo(col.widthMm - col.coverMm));
      expect(d.center.y, greaterThanOrEqualTo(col.coverMm));
      expect(d.center.y, lessThanOrEqualTo(col.depthMm - col.coverMm));
    }
  });

  test('the ties are drawn at their spacing, one at each end', () {
    final elev = views.firstWhere((v) => v.label.contains('ELEVATION'));
    final ties = elev.view.entities
        .whereType<Seg>()
        .where((s) => (s.a.y - s.b.y).abs() < 0.01)
        .toList();
    expect(ties.length, greaterThanOrEqualTo(15));
    final ys = ties.map((s) => s.a.y).toList()..sort();
    for (var i = 1; i < ys.length; i++) {
      expect(ys[i] - ys[i - 1], lessThanOrEqualTo(col.tieSpacingMm + 0.51));
    }
  });

  test('the plate passes its own self-check', () {
    final result = const LayoutEngine().compose(
      views: views,
      paper: const Paper(size: PaperSize.a2),
      block: const TitleBlock(
        project: '',
        title: 'COLUMN C1',
        sheetNo: 'S-04',
        revision: 'A',
      ),
    );
    final sheet = result.sheets.first;
    final tally = <String, int>{};
    final prims = const Emitter().sheet(sheet, tally: tally);
    for (final f in const SelfCheck().run(sheet, prims, tally: tally)) {
      expect(f.pass, isTrue, reason: f.toString());
    }
  });
}
