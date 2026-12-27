import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/water_section_engine.dart';

/// 4-3-2-7 item هـ, p.4-75: ρmin = 0.15 % below 200 mm and 0.30 % above 600 mm,
/// interpolated between them on the thickness.
void main() {
  test('the two printed ends', () {
    expect(tankWallMinRatioPercent(150), 0.15);
    expect(tankWallMinRatioPercent(200), 0.15);
    expect(tankWallMinRatioPercent(600), 0.30);
    expect(tankWallMinRatioPercent(750), 0.30);
  });

  test('the straight line between them', () {
    // 400 mm is halfway: 0.15 + (400-200)/400 x 0.15 = 0.225
    expect(tankWallMinRatioPercent(400), closeTo(0.225, 1e-9));
    // 300 mm: 0.15 + 100/400 x 0.15 = 0.1875
    expect(tankWallMinRatioPercent(300), closeTo(0.1875, 1e-9));
    // and it rises all the way, never steps
    var last = 0.0;
    for (var t = 100.0; t <= 700; t += 25) {
      final r = tankWallMinRatioPercent(t);
      expect(r, greaterThanOrEqualTo(last));
      last = r;
    }
  });
}
