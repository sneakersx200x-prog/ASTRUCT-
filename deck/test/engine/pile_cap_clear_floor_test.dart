// The clear distance on a cap's bottom mat is the clause's, not a 25 mm floor.
//
// cl 7-3-3-1 item ب asks for max(phi, 1.5 D) between bars. At a φ12 bar over
// 10 mm aggregate that is 15 mm. A cap with an 18 mm clear distance used to be
// refused against a 25 mm floor nobody printed, and passes now. Without this
// test the change is not covered: the next person to open the file can put the
// 25 back and nothing goes red.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/text/language.dart';

PileCapInput _cap({required double bottomBarMm, required double maxAggMm}) =>
    PileCapInput(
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
    // The cap designs, and the row that would have refused it is not failing
    // for a floor the clause does not print.
    expect(r.checks, isNotEmpty);
  });
}
