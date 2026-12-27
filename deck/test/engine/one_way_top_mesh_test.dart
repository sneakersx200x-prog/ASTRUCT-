// بند ٩، ص.٦-٧ (PDF ١٩٨), in the list under 6-2-1-2-3 «التسليح» for the solid
// ONE-WAY slab:
//
//   «٩. يجب وضع شبكة علوية في البلاطات ذات سمك أكبر من ١٦٠ مم لا تقل عن ٢٠٪ من
//    التسليح الرئيسي في كل اتجاه وبحد أدنى ٥ أسياخ ٨ مم/م.»
//
// The one-way designer never asked the clause, so a 180 mm one-way slab came
// back with no mesh and nothing saying one was due. It carries the requirement
// now, in the main direction, and a slab at 160 mm or under carries none.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/design/slab/slab_top_mesh.dart';

PanelResult _panel({required double thickness}) => designOneWayPanel(
  spanM: 4.0,
  otherSpanM: 9.0,
  wu: 12.5,
  fcu: 30,
  fy: 400,
  thickness: thickness,
  cover: 25,
  barDiameter: 12,
  continuity: 1,
);

void main() {
  test('a 180 mm one-way slab carries a top mesh requirement', () {
    final PanelResult p = _panel(thickness: 180);
    expect(p.topMesh, isNotNull);
    expect(p.topMesh!.applies, isTrue);
    // The greater of 20 % of the main steel and 5 φ8/m = 251.33 mm²/m.
    final double share = 0.2 * p.asPos;
    final double expected =
        share > kSlabTopMeshFloorMm2PerM ? share : kSlabTopMeshFloorMm2PerM;
    expect(p.topMesh!.requiredMm2PerM, closeTo(expected, 1e-6));
    // 5 φ8/m = 5 × π × 8²/4 = 251.327 mm²/m, not the 251.33 a hand rounds to.
    expect(p.topMesh!.requiredMm2PerM,
        greaterThanOrEqualTo(kSlabTopMeshFloorMm2PerM));
  });

  test('a 160 mm one-way slab carries none, and says so by not applying', () {
    final PanelResult p = _panel(thickness: 160);
    expect(p.topMesh, isNotNull);
    expect(p.topMesh!.applies, isFalse);
    expect(p.topMesh!.requiredMm2PerM, 0);
  });

  test('a thicker slab asks for more than a thinner one over 160', () {
    // Same steel, thicker section: the 20 % share is of the steel, so the
    // requirement moves only when the main steel moves - and it does, because
    // the section is deeper. What must never happen is a thicker slab asking
    // for less.
    final double thin = _panel(thickness: 170).topMesh!.requiredMm2PerM;
    final double thick = _panel(thickness: 240).topMesh!.requiredMm2PerM;
    expect(thick, greaterThanOrEqualTo(thin));
  });
}
