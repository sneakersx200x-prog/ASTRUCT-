import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/input/tools/development_length.dart';

/// The storey lap is a length of bar, and a length of bar is a function of the
/// bar. It was a flat 1.04 m, which is short of the clause for every diameter
/// the app designs: 18% short on 12 mm, 42% on 25 mm. A lap that is short is
/// steel that is not ordered, printed in a schedule a contractor builds from.
void main() {
  test('the storey lap grows with the bar and never falls below table 4-9', () {
    double previous = 0;
    for (final double phi in <double>[12, 14, 16, 18, 20, 22, 25]) {
      final double lapM = columnLapPerBarM(barDiaMm: phi, fy: 360, fcu: 25);
      final double tableMm =
          table49LengthFor(phiMm: phi, fy: 360, fcu: 25) ?? 0;
      expect(lapM, greaterThan(previous),
          reason: 'a thicker bar needs a longer lap');
      expect(lapM * 1000, greaterThanOrEqualTo(tableMm),
          reason: 'the lap on $phi mm is below table 4-9');
      previous = lapM;
    }
  });

  test('the lap is the clause lap, not the sheet constant', () {
    // 1.04 m was the sheet's number. It must not come back as a default.
    expect(columnLapPerBarM(barDiaMm: 20, fy: 360, fcu: 25),
        isNot(closeTo(1.04, 0.001)));
    expect(columnLapPerBarM(barDiaMm: 25, fy: 360, fcu: 25),
        greaterThan(1.04),
        reason: 'a 25 mm bar laps longer than the sheet constant');
  });
}
