// The layer vocabulary: a bar is never heavier than the outline it sits in, and
// a dimension is never heavier than the member it measures.

import 'package:astruct/design/sheet_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the outline is the heaviest line and the steel sits under it', () {
    const concrete = SheetSeg(SheetPoint(0, 0), SheetPoint(1, 0));
    const bar = SheetSeg(SheetPoint(0, 0), SheetPoint(1, 0),
        layer: SheetLayer.rebar);
    const dim = SheetSeg(SheetPoint(0, 0), SheetPoint(1, 0),
        layer: SheetLayer.dim);
    expect(concrete.weightMm, kPlotOutlineMm);
    expect(bar.weightMm, lessThan(concrete.weightMm));
    expect(dim.weightMm, lessThan(bar.weightMm));
  });

  test('a strong bar stays below the outline it sits in', () {
    const strongBar = SheetSeg(SheetPoint(0, 0), SheetPoint(1, 0),
        strong: true, layer: SheetLayer.rebar);
    expect(strongBar.weightMm, lessThanOrEqualTo(kPlotOutlineMm));
  });

  test('a dashed line says so, and a plain one does not', () {
    const hidden = SheetSeg(SheetPoint(0, 0), SheetPoint(1, 0),
        dashed: true, layer: SheetLayer.hidden);
    const plain = SheetSeg(SheetPoint(0, 0), SheetPoint(1, 0));
    expect(hidden.lineType, 'DASHED');
    expect(plain.lineType, 'CONTINUOUS');
  });
}
