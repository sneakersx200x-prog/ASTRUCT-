// A beam the storey caps: the depth is all it can have, so the answer is the
// section it has with compression steel (cl 4-2-1-2-4-د), not an empty row.
//
// Before this, the search accepted a section only when the moment was inside
// the singly reinforced limit at both faces. A beam whose headroom stopped it
// short of that came back with depth 0, steel 0 and no design at all - the card
// printed nothing, and nothing on it said a section that would work existed.
//
// The doubly route is offered only at the cap, and only after every depth the
// storey allows has been tried singly: item 4 of p.4-9 prefers a section that
// does not lean on compression steel for strength, so enlarging the section
// still wins wherever there is room to enlarge it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';

ContinuousBeamResult _span() =>
    ContinuousBeam([BeamSpan(lengthM: 6, wKnm: 40)]).solve();

BeamDesign _design({double maxDepthMm = 0}) => designBeamLine(
  _span(),
  BeamDesignInputs(fcu: 30, fy: 420, maxDepthMm: maxDepthMm),
)!;

void main() {
  test('a capped beam keeps its capped depth and gets a design', () {
    final d = _design(maxDepthMm: 450);
    // Before this change: depthMm 0, asPosMm2 0, and a row that printed no
    // section at all.
    expect(d.depthMm, 450);
    expect(d.asPosMm2, greaterThan(0));
    // The proof that the compression steel is what carries it: the moment is
    // over the singly reinforced limit at this depth, and the row still has a
    // section.
    expect(d.muKNm, greaterThan(d.muLimKNm));
  });

  test('with room to grow, the section stays singly reinforced', () {
    // The same load with no cap: the search reaches a depth where the singly
    // reinforced section carries it, and takes that one.
    final d = _design();
    expect(d.depthMm, greaterThan(450));
    expect(d.muKNm, lessThanOrEqualTo(d.muLimKNm));
    expect(d.asPosMm2, greaterThan(0));
  });
}
