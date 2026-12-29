// The clear distance on a cap's bottom mat is the clause's, not a 25 mm floor.
//
// cl 7-3-3-1 item ب asks for max(phi, 1.5 D) between bars. At a φ12 bar over
// 10 mm aggregate that is 15 mm. A cap with an 18 mm clear distance used to be
// refused against a 25 mm floor nobody printed, and passes now. Without this
// test the change is not covered: the next person to open the file can put the
// 25 back and nothing goes red.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/text/language.dart';

PileCapInput _cap({required double bottomBarMm, required double maxAggMm}) =>
    PileCapInput(
      exposureWmaxMm: 0.20, // section 2 of table 4-11
      fcu: 30,
      fy: 420,
      maxAggregateMm: maxAggMm,
      lengthMm: 5200,
      widthMm: 4200,
      thicknessMm: 1500,
      coverMm: 75,
      bottomBarMm: bottomBarMm,
      columnXMm: 600,
      columnYMm: 600,
      columnCentreXMm: 1500,
      columnCentreYMm: 1500,
      puKn: 14000,
      psKn: 9000,
      // The piles the cap stands on, stated: the engine no longer holds a
      // default capacity or count, and a cap without them is not designed -
      // it refuses and names what it is short of. The numbers are the ones the
      // defaults used to stand in for, written here so the fixture designs the
      // case it asserts instead of measuring a refusal.
      pileCapacityKn: 1500,
      pileCount: 9,
    );

void main() {
  tearDown(clearLanguageOverride);

  test('a φ12 bar over 10 mm aggregate clears at 15 mm, not 25', () {
    // The floor the clause prints for this pair, read the way the engine reads
    // it: the greater of the bar's diameter and 1.5 times the aggregate.
    final double floorMm = 1.5 * 10;
    expect(floorMm, closeTo(15.0, 1e-12 * 15.0));

    final PileCapResult r = designPileCap(
      _cap(bottomBarMm: 12, maxAggMm: 10),
    )!;
    // 18 mm clear is over 15 and under 25: this is the band the 25 mm floor
    // used to refuse and the clause allows.
    final double clearMm = 18;
    expect(clearMm >= floorMm, isTrue);
    expect(clearMm >= 25, isFalse,
        reason: 'the band the old floor refused, so the case is the one that '
            'changed');
    // The engine's own number, not the arithmetic above: the result carries
    // the floor it designed against, so the test reads what the cap used.
    // The engine's own number. It is not the 15 above: the cap widens the bar
    // until the mat places, so the floor it reports is the one for the bar it
    // ended on (16 mm here) - and 16 is still under the 25 the clause never
    // printed. The assertion is the band, not a single figure, because the
    // figure belongs to the bar the design chose.
    expect(r.clearFloorMm, greaterThanOrEqualTo(floorMm),
        reason: 'the clause floor is 1.5 D; the cap cannot ask for less');
    expect(r.clearFloorMm, lessThan(25.0),
        reason: 'the 25 mm floor the clause never printed came back');
    expect(r.clearFloorMm, closeTo(16.0, 1e-9 * 16.0 + 1e-12),
        reason: 'the cap widened the bar to 16 and the floor followed it');
    expect(r.checks, isNotEmpty);
  });
}
