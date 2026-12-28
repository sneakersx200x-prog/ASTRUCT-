// The sample's service ratio is a division, and it is the same division the
// loads engine does.
//
// The footing sample carried 1.44496908375492 as a literal. Twelve digits is the
// tell of a division someone ran once and pasted, and a frozen division is right
// until the dead/live split changes and then silently wrong. It is now written
// as Loads!C32 / Loads!C35, and this holds it against the loads engine's own
// arithmetic for the same workbook inputs - so if the loads chain changes, the
// sample does not drift away from it quietly.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/loads/loads_engine.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';

void main() {
  test('the sample ratio is C32 / C35 = 12.853 / 8.895', () {
    expect(sampleServiceRatio, closeTo(12.853 / 8.895, 1e-15));
    expect(sampleServiceRatio, closeTo(1.44496908375492, 1e-13));
    expect(sampleFootingsConfig.serviceRatio, sampleServiceRatio);
  });

  test('it is the ratio the loads engine computes for the same inputs', () {
    final loads = computeLoads(referenceLoadsInputs())!;
    final ratio = serviceRatioOf(loads)!;
    expect(loads.ultimateFloor, closeTo(12.853, 1e-9));
    expect(loads.service, closeTo(8.895, 1e-12));
    expect(ratio.raw, closeTo(sampleServiceRatio, 1e-12));
    expect(ratio.capped, isFalse);
  });

  test('and it is not the 1.5 cap', () {
    expect(sampleServiceRatio, isNot(closeTo(1.5, 1e-3)));
    expect(ServiceRatio.cap, 1.5);
  });
}
