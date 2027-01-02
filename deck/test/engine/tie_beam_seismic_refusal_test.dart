// A tie beam in a seismic building is a member with a force in it, and the
// force is not in this build.
//
// The engine designed every tie on its own weight and printed a warning line
// under the bars: "this reinforcement is the clause minimum and not an
// analysis". A warning beside a bar is a bar that gets built: the row looked
// finished, the bill counted it, and the one load the tie exists for was not
// in the number. A missing load is not a missing check - the answer is that
// there is no design.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/tie_beam_engine.dart';

List<TieBeamPoint> _twoPoints() => const <TieBeamPoint>[
  TieBeamPoint(
    column: 'C1',
    i: 0,
    j: 0,
    xM: 0,
    yM: 0,
    footingWidthM: 2.0,
    footingLengthM: 2.0,
  ),
  TieBeamPoint(
    column: 'C2',
    i: 1,
    j: 0,
    xM: 5,
    yM: 0,
    footingWidthM: 2.0,
    footingLengthM: 2.0,
  ),
];

void main() {
  test('a seismic project gets no tie design, and the refusal names why', () {
    final TieBeamDesign d = designTieBeams(
      _twoPoints(),
      config: const TieBeamConfig(fcu: 30, fy: 400),
      seismic: true,
    );
    expect(d.runs, isEmpty,
        reason: 'the tie was designed on its own weight in a seismic building');
    // The refusal of the whole member, not a refused pair: `refused` is per
    // pair and `designed` does not read it, so a sentence parked there reached
    // the bill as "no two footings face each other closely enough".
    expect(d.refusal, isNotNull);
    final String said = d.refusal!;
    expect(said.contains('8-8-2-6'), isTrue, reason: said);
    expect(said.contains('not a design'), isTrue, reason: said);
  });

  test('a project that is not seismic keeps its tie design', () {
    // The refusal is about the force the seismic action puts in the tie, not
    // about ties: a building with no seismic case has no such force to miss,
    // and its tie is designed as before.
    final TieBeamDesign d = designTieBeams(
      _twoPoints(),
      config: const TieBeamConfig(fcu: 30, fy: 400),
    );
    expect(d.runs, isNotEmpty);
    expect(d.runs.first.barCount, greaterThan(0));
  });
}
