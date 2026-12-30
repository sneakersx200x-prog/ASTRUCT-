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
}
