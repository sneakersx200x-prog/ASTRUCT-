// An effective depth is read off the bars, and a section whose bars do not fit
// has none.
//
// `beamLayerDepthMm` used to return `depth - cover` for a layout it could not
// count: a bar sitting on the cover with no stirrup and no radius of its own.
// That is deeper than any bar the width can hold, and the flexure limit read at
// it is a capacity the drawing cannot build - the section is accepted on a
// depth nobody can pour.
//
// The negative case first: a layout that cannot be counted has no depth, and a
// section that cannot hold its bars is not a candidate.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/bar_schedule.dart';

void main() {
  test('a layout the width cannot hold has no effective depth', () {
    // 3600 mm2 of steel in a 200 mm web: no diameter in the sheet's list fits
    // in one row, and the layout says why instead of counting a row.
    final BeamBarLayout layout = beamBarLayout(
      requiredMm2: 3600,
      widthMm: 200,
      coverMm: 40,
      stirrupMm: 8,
      nominalMaxAggMm: 20,
      sheetMm: const <double>[16, 18, 20, 22, 25],
    );
    expect(layout.counted, isFalse,
        reason: 'the fixture is supposed to be a layout nobody can build');

    final double? d = beamLayerDepthMm(
      depthMm: 500,
      coverMm: 40,
      layout: layout,
    );
    expect(d, isNull,
        reason: 'the depth used to be depth - cover = 460 for a layout that has '
            'no rows: 460 is deeper than any bar that fits, and the capacity '
            'read at it is a capacity the drawing cannot build');
  });

  test('the same bars that fit do give a depth, and it is below depth - cover',
      () {
    final BeamBarLayout layout = beamBarLayout(
      requiredMm2: 600,
      widthMm: 250,
      coverMm: 40,
      stirrupMm: 8,
      nominalMaxAggMm: 20,
      sheetMm: const <double>[16],
    );
    expect(layout.counted, isTrue);
    final double? d = beamLayerDepthMm(
      depthMm: 500,
      coverMm: 40,
      layout: layout,
    );
    expect(d, isNotNull);
    expect(d!, lessThan(460),
        reason: 'the stirrup and the bar radius sit inside depth - cover');
  });
}
