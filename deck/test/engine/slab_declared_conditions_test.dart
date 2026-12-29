// The two declarations 4-3-2's waiver rests on are the engineer's, not the
// engine's. They used to default to true, so every slab skipped the deflection
// calculation on two decisions nobody had taken - the same defect as a default
// aggregate size: a value that decides a number and that nobody entered.
//
// With either missing the waiver does not apply, and the condition row says
// unknown with the declaration named. This file holds both halves: the default
// is gone, and the row says why it cannot decide.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/layout/layout_engine.dart';
import 'package:astruct/engine/design/slab/slab_thickness_path.dart';

void main() {
  test('with no declaration the waiver is not applied, and it says which one',
      () {
    // A 4.00 m simply supported slab at fy 420: every other condition of the
    // table stands, so the only thing that can stop the waiver is the
    // declaration.
    final w = deflectionWaiver(
      shortSpanM: 4.0,
      fyMpa: 420,
      shortContinuity: 0,
    );
    expect(w.applies, isFalse,
        reason: 'nobody declared the element ordinary: the waiver may not run');
    expect(w.reason, contains('4-3-2'));
    expect(w.reason, contains('ordinary'));

    // Declared both ways, it applies: the arithmetic is unchanged.
    final declared = deflectionWaiver(
      shortSpanM: 4.0,
      fyMpa: 420,
      shortContinuity: 0,
      ordinaryUse: true,
      finishesTolerate: true,
    );
    expect(declared.applies, isTrue);
  });

  test('the condition row reads unknown, with the missing declaration named',
      () {
    final path = slabThickness(
      shortMm: 4000,
      longMm: 4000,
      liveKnm2: 2.0,
      fy: 420,
      betaP: 1.0,
      shortContinuity: 0,
      ordinaryUse: null,
      finishesTolerate: true,
    );
    final ordinary = path.conditionsMet.firstWhere(
      (c) => c.name.contains('ordinary building'),
    );
    expect(ordinary.result, ConditionResult.unknown);
    expect(ordinary.against, contains('not stated'));

    final finishes = path.conditionsMet.firstWhere(
      (c) => c.name.contains('tolerate deflection'),
    );
    expect(finishes.result, ConditionResult.pass);

    // Declared not ordinary: a fail, not an unknown - the engineer answered.
    final notOrdinary = slabThickness(
      shortMm: 4000,
      longMm: 4000,
      liveKnm2: 2.0,
      fy: 420,
      betaP: 1.0,
      shortContinuity: 0,
      ordinaryUse: false,
      finishesTolerate: true,
    );
    expect(
      notOrdinary.conditionsMet
          .firstWhere((c) => c.name.contains('ordinary building'))
          .result,
      ConditionResult.fail,
    );
  });
}
