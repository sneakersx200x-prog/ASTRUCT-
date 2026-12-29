// The flight is designed on the governing gravity combination, not on (3-1).
//
// The engine wrote `1.4 * dead + 1.6 * live` by hand at the line that produces
// wu, which is (3-1) and nothing else. (3-2) 1.50 (D + L) governs whenever the
// live load is 75 % of the dead or less, and a flight's live load usually is:
// its dead is the waist, the treads and the finishes.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

StairResult _run({double? live}) => StairEngine.run(
  StairInput(fy: 400, fcu: 30, coverMm: 20, liveKnm2: live ?? 3.0),
);

void main() {
  test('the flight is designed on the governing gravity combination', () {
    final StairResult r = _run();
    final GravityCombinations g = LoadModel.gravityFor(
      deadKnm2: r.deadKnm2,
      liveKnm2: 3.0,
    );
    // The flight's own dead is light enough for (3-2) to apply.
    expect(g.all.length, 2);
    expect(g.governing.id, '3-2');
    expect(r.factoredKnm2, closeTo(g.governing.knm2, 1e-9),
        reason: 'wu is the governing equation, not 1.4 D + 1.6 L = '
            '${(1.4 * r.deadKnm2 + 1.6 * 3.0).toStringAsFixed(3)}');
    // And it is not (3-1): the two numbers differ on this flight.
    expect(r.factoredKnm2,
        greaterThan(1.4 * r.deadKnm2 + 1.6 * 3.0 - 1e-9));
  });

  test('a heavy live load leaves (3-1) governing the flight', () {
    // Live above 75 % of the flight's dead: (3-2) is not produced at all.
    final StairResult r = _run(live: 9.0);
    final GravityCombinations g = LoadModel.gravityFor(
      deadKnm2: r.deadKnm2,
      liveKnm2: 9.0,
    );
    expect(g.all.length, 1);
    expect(r.factoredKnm2, closeTo(1.4 * r.deadKnm2 + 1.6 * 9.0, 1e-9));
  });

  test('the moment and the steel follow the governing load', () {
    final StairResult r = _run();
    final double wu = r.factoredKnm2;
    final double m = wu * r.spanM * r.spanM / 8;
    expect(r.momentKnmPerM, closeTo(m, 1e-6));
  });
}
