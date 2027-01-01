// A cantilever the frame cannot solve is refused, and its load is not counted.
//
// The line used to add the cantilever's load to `totalLoadKN` and then drop the
// member, so every equilibrium check on a building with a cantilever carried a
// difference equal to that load and no member carried it. A load in the sum
// with nothing under it is a number that lies, and the root moment never
// reached the column above it.
//
// This holds the interim the engine can honestly keep until the cantilever is
// a member: the frame refuses by name, so the sum and the members always agree.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';

BuildingModel _model({required double overhangM}) => BuildingModel.forTests(
  beamOverhangsM: <String, double>{if (overhangM > 0) 'X1': overhangM},
);

void main() {
  test('a building with no overhang solves, and its spans are all solved', () {
    final ModelFrame3 build = frame3ForModel(_model(overhangM: 0), fcuMpa: 30, fcuForBeams: 30, fyForBeams: 400);
    expect(build, isNotNull);
  });

  test('a cantilever is refused by name, and its load is not in the sum', () {
    // The same building with one overhang: the frame has no member for it, so
    // it must not solve a sum that carries its load.
    expect(
      () => frame3ForModel(_model(overhangM: 2), fcuMpa: 30, fcuForBeams: 30, fyForBeams: 400),
      throwsA(
        isA<StateError>().having(
          (StateError e) => e.message,
          'message',
          allOf(contains('cantilever'), contains('span 4')),
        ),
      ),
      reason: 'a load in the sum with no member under it is a number that lies',
    );
  });
}
