// The frame is designed on 1.40 D.L. + 1.60 L.L., not on the service sum.
//
// The screen takes the two service loads and the engine applied neither factor:
// 30 kN/m where the building's own path passes 44, so every beam and column
// designed from that page was designed on 68.2 per cent of its load. The field
// beside it called the pair "the factored line loads", which is what made the
// number read as the design load.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/portal_frame_engine.dart';
import 'package:astruct/engine/design/loads/gravity_combination.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart'
    show DuctilityLevel;

void main() {
  test('the design load is the combination engine\'s, not the two fields added', () {
    // The combination engine answers 1.40 x 20 + 1.60 x 10 = 44.0 for this
    // pair, and that is the number the frame is solved on - not 30.0, and not a
    // factor written in the frame's own file.
    const PortalFrameInput input = PortalFrameInput(fcu: 30, fy: 400);
    expect(input.totalKNm, closeTo(44.0, 1e-9));
    expect(
      input.totalKNm,
      closeTo(
        governingGravityCombination(deadKnm2: 20, liveKnm2: 10).knm2,
        1e-12,
      ),
      reason: 'the frame and the building read one combination, not two',
    );
    // The service loads themselves are untouched: the factors are applied where
    // the frame reads the load, not stored into the fields.
    expect(input.deadKNm, 20);
    expect(input.liveKNm, 10);
  });

  test('the frame the screen shows is the frame at 44 kN/m', () {
    // The numbers a reader was given when the page was solved on 30, and the
    // numbers it is solved on now. Everything linear in w moves by 44/30.
    final PortalFrameDesign d = designPortalFrame(
      const PortalFrameInput(
        fcu: 30,
        fy: 400,
        ductility: DuctilityLevel.adequate,
        columnContinuous: false,
      ),
    );
    expect(d.analysis.beamEndMomentKNm, closeTo(88.936416, 1e-6)); // 60.638465
    expect(d.analysis.beamShearKN, closeTo(132.0, 1e-9)); // 90
    // And the consequence: the default column is past its diagram on its own
    // design load, which the service sum hid at 76.6 per cent.
    expect(d.verdict, 'FAIL');
    expect(d.reason, contains('105%'));
  });
}
