// The deflection verdict has three answers, and the third one is the reason
// this file exists.
//
// The verdict used to be `deflectionOk => thicknessOk`: a panel whose thickness
// met the span/depth rule was reported as passing a deflection nobody had
// computed. The calculation is in slab_deflection.dart, complete, and the
// stairs are its only caller.
//
// So the tests below pin three things:
//   1. an exempt panel is exempt, and it is not a pass;
//   2. a panel with no exemption and no calculation is not computed, and it
//      names the input it is waiting for;
//   3. a passing thickness never makes the deflection pass. That is the
//      regression: if someone writes `deflectionOk => thicknessOk` again, the
//      third test goes red.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_two_way.dart';

TwoWayDesign _panel({
  double shortSpan = 5.0,
  double longSpan = 5.0,
  bool stiffnessChecked = true,
  bool ordinaryUse = true,
  bool finishesTolerate = true,
}) {
  final d = designTwoWaySolid(
    shortSpan: shortSpan,
    longSpan: longSpan,
    wuKnm2: 12.853,
    wDeadKnm2: 6.895,
    wLiveKnm2: 2.0,
    fcu: 30,
    fy: 400,
    coverMm: 20,
    barMm: 10,
    shortContinuity: 2,
    longContinuity: 2,
    ordinaryUse: ordinaryUse,
    finishesTolerate: finishesTolerate,
    stiffnessChecked: stiffnessChecked,
  );
  expect(d, isNotNull, reason: 'the panel should design');
  return d!;
}

void main() {
  test('an exempt panel is exempt, and it is not a pass', () {
    final d = _panel();
    expect(d.thicknessPath.skipDeflectionAvailable, isTrue,
        reason: 'a 5 m panel on both routes should be exempt');
    expect(d.deflectionState, SlabDeflectionState.exempt);
    expect(d.deflectionOk, isFalse,
        reason: 'exempt is not computed, and it is not a pass');
    expect(d.deflectionMissingInput, isNull);
    expect(d.deflectionLine, contains('exempt'));
  });

  test('a panel with no exemption is not computed, and it names the input',
      () {
    // 7 m is outside the span/depth exemption, so the calculation is the only
    // thing that closes the panel - and this design cannot run it.
    final d = _panel(shortSpan: 7.0, longSpan: 7.0);
    expect(d.thicknessPath.skipDeflectionAvailable, isFalse,
        reason: 'a 7 m span is outside the exemption');
    expect(d.deflectionState, SlabDeflectionState.notComputed);
    expect(d.deflectionOk, isFalse);
    // The service moment is computed now: the panel's own service loads reach
    // `slabPanelDeflection`. What is still missing is the sustained share of the
    // live load, which the code leaves to the designer.
    expect(d.deflectionMissingInput, contains('sustained share'));
    expect(d.deflectionLine, contains('not computed'));
    expect(d.deflectionLine, contains('sustained share'));
  });

  test('a passing thickness never makes the deflection pass', () {
    final d = _panel(shortSpan: 7.0, longSpan: 7.0);
    // The fixture has to be one where the thickness rule passes, or the
    // regression assertion below is vacuous: with thicknessOk false, a getter
    // that returned thicknessOk would return false and `isNot(false)` would
    // pass. So the fixture's thickness pass is asserted, not assumed.
    expect(d.thicknessOk, isTrue,
        reason: 'the regression test is only meaningful on a panel whose '
            'thickness passes');
    // And the state is pinned, so a getter that returns the thickness under
    // another name is caught as well.
    expect(d.deflectionState, SlabDeflectionState.notComputed);
    // The regression this file exists for: the old getter returned exactly
    // this value, so a pass here is the defect coming back.
    expect(d.deflectionOk, isNot(d.thicknessOk),
        reason: 'the deflection must not be the thickness rule wearing its '
            'name; if these two agree, one of them is not being computed');
    expect(d.deflectionOk, isFalse);
  });
}
