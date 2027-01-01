// The stair's crack width, on the service moment of its waist.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;

StairInput _input({ExposureSection? section}) => StairInput(
      coverMm: 25,
      fcu: 30,
      fy: 420,
      liveKnm2: 3.0,
      exposureSection: section,
    );

void main() {
  test('the waist carries a crack width at the project section', () {
    final StairResult r = StairEngine.run(_input(section: ExposureSection.second));
    expect(r.crack, isNotNull);
    expect(r.crack!.computed, isTrue);
    expect(r.crack!.width!.wMaxMm, closeTo(0.20, 1e-9));
  });

  test('no section: the stair refuses the crack check by name', () {
    final StairResult r = StairEngine.run(_input());
    expect(r.crack, isNotNull);
    expect(r.crack!.computed, isFalse);
  });

  serviceMomentTests();
}

// The service moment is built from the unfactored loads, not from the design
// moment and a ratio.
//
// `serviceMomentKnm: m * (serviceLoad / wu)` was in the tree, and it is the
// third instance today of a number wearing a name it has not earned: it is
// algebraically equal to the unfactored moment only while the moment stays
// linear in w, and it makes the service moment depend on the design
// combination that happened to govern. These two tests hold the equality that
// has to survive the change, and the pattern that must not come back.
void serviceMomentTests() {
  test('the service moment is w L^2/8 on the unfactored loads, to the digit '
      'the ratio form gave', () {
    final StairInput i = _input(section: ExposureSection.second);
    final StairResult r = StairEngine.run(i);
    final double wService = r.deadKnm2 + i.liveKnm2;
    final double span = r.spanM;
    final double byHand = wService * span * span / 8;
    // The ratio form, written out: m was wu L^2/8, so m (wService / wu) is
    // wService L^2/8. The two agree, and this asserts the number did not move.
    final double byRatio = r.momentKnmPerM * (wService / r.factoredKnm2);
    expect(byHand, closeTo(byRatio, 1e-9));
    expect(r.crack!.serviceMomentKnm!, closeTo(byHand, 1e-9));
  });

  test('and it does not move when the design combination does', () {
    // The same stair at a live load that flips the governing combination from
    // (3-1) to (3-2): the service moment follows the unfactored loads only, so
    // it stays wService L^2/8 whatever the design moment became.
    final StairResult light = StairEngine.run(StairInput(
      coverMm: 25,
      fcu: 30,
      fy: 420,
      liveKnm2: 3.0,
      exposureSection: ExposureSection.second,
    ));
    final StairResult heavy = StairEngine.run(StairInput(
      coverMm: 25,
      fcu: 30,
      fy: 420,
      liveKnm2: 1.0,
      exposureSection: ExposureSection.second,
    ));
    double serviceOf(StairResult r) =>
        (r.deadKnm2 + (identical(r, light) ? 3.0 : 1.0)) * r.spanM * r.spanM / 8;
    expect(light.crack!.serviceMomentKnm!, closeTo(serviceOf(light), 1e-9));
    expect(heavy.crack!.serviceMomentKnm!, closeTo(serviceOf(heavy), 1e-9));
    expect(light.factoredKnm2, isNot(closeTo(heavy.factoredKnm2, 1e-9)));
  });
}
