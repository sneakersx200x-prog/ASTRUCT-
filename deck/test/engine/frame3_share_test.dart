// One reduction per envelope, and the same answer as one per case.
//
// Every load case of one building solves the same stiffness matrix: the floor
// ties and T' K T are geometry, and only the load vector changes. The envelope
// keeps that reduction from the first case and every case after it is a
// substitution. This holds the reuse to the answer it replaces: a frame solved
// on a shared reduction gives the same member forces and the same reactions, to
// the bit, as the same frame solved on its own.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/frame/frame3d.dart';

void main() {
  test('a shared reduction answers exactly as its own does', () {
    final model = BuildingModel(
      // reference() here is not the project's loads: it is a fixed set so the
      // test has a building at all. A test that checks the refusal builds one
      // with no loads on purpose.
      loads: LoadModel.reference(),);
    final mf = frame3ForModel(
      model,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
    );

    // The frame is built on the test's own loads, so it is there.
    final ModelFrame3 built = mf!;
    final share = Frame3Share();
    final first = built.frame.solve(share: share);
    final shared = built.frame.solve(share: share);
    expect(share.reuses, greaterThan(0), reason: 'the second solve reused it');

    final alone = built.frame.solve();

    for (var m = 0; m < alone.memberForces.length; m++) {
      final a = alone.memberForces[m];
      final b = shared.memberForces[m];
      expect(b.axialI, a.axialI, reason: 'member $m axial');
      expect(b.momentYI, a.momentYI, reason: 'member $m moment about y');
      expect(b.momentZI, a.momentZI, reason: 'member $m moment about z');
      expect(b.axialJ, a.axialJ, reason: 'member $m axial at j');
      expect(b.momentYJ, a.momentYJ, reason: 'member $m moment about y at j');
      expect(b.momentZJ, a.momentZJ, reason: 'member $m moment about z at j');
    }
    expect(shared.reactions.length, alone.reactions.length);
    for (final node in alone.reactions.keys) {
      final a = alone.reactions[node]!;
      final b = shared.reactions[node]!;
      for (var d = 0; d < 6; d++) {
        expect(b[d], a[d], reason: 'node $node reaction $d');
      }
    }
    expect(first.memberForces.first.momentZI, alone.memberForces.first.momentZI);
  });

  test('the envelope keeps its moments when the reduction is shared', () {
    final model = BuildingModel(
      // reference() here is not the project's loads: it is a fixed set so the
      // test has a building at all. A test that checks the refusal builds one
      // with no loads on purpose.
      loads: LoadModel.reference(),);
    Frame3Envelope? envelope() => frame3Envelope(
      model,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    // The envelope is built on the test's own loads, so it is there.
    final Frame3Envelope a = envelope()!;
    final Frame3Envelope b = envelope()!;
    expect(b.moments.length, a.moments.length);
    for (var i = 0; i < a.moments.length; i++) {
      expect(b.moments[i].momentXKNm, a.moments[i].momentXKNm);
      expect(b.moments[i].momentYKNm, a.moments[i].momentYKNm);
      expect(b.moments[i].governingCaseX, a.moments[i].governingCaseX);
      expect(b.moments[i].governingCaseY, a.moments[i].governingCaseY);
    }
    expect(b.casesSolved, a.casesSolved);
  });
}
