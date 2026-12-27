// The clear height under the deepest beam at a joint, against hand arithmetic,
// and the rule that a joint the frame did not solve is not a zero.
//
// 3.00 m storey, 600 mm beam: 3.00 - 0.60 = 2.40 m clear.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/loads/clear_height.dart';

void main() {
  group('a joint the frame solved', () {
    test('is the storey height less the beam, in metres', () {
      final r = wallClearHeightAtJoint(
        storeyHeightM: 3.0,
        jointCode: 'C1',
        depthMmByJoint: const <String, double>{'C1': 600},
      );
      expect(r.metres, closeTo(2.4, 1e-9));
      expect(r.known, isTrue);
      expect(r.working, contains('2.40 m clear'));
    });

    test('a deeper beam on the same joint lowers the clear height', () {
      final shallow = wallClearHeightAtJoint(
        storeyHeightM: 3.0,
        jointCode: 'C1',
        depthMmByJoint: const <String, double>{'C1': 500},
      ).metres!;
      final deep = wallClearHeightAtJoint(
        storeyHeightM: 3.0,
        jointCode: 'C1',
        depthMmByJoint: const <String, double>{'C1': 900},
      ).metres!;
      expect(shallow, closeTo(2.5, 1e-9));
      expect(deep, closeTo(2.1, 1e-9));
      expect(deep, lessThan(shallow));
    });
  });

  group('a column at the same joint', () {
    test('3.50 m storey over a 650 mm joint is 2.85 m clear', () {
      // The frame's own figure for this joint: 3.50 - 0.65 = 2.85. If this
      // function answers anything else, the frame and the column disagree about
      // the same height and the difference is real, not rounding.
      final r = wallClearHeightAtJoint(
        storeyHeightM: 3.5,
        jointCode: 'C1',
        depthMmByJoint: const <String, double>{'C1': 650},
      );
      expect(r.metres, closeTo(2.85, 1e-9));
      expect(r.known, isTrue);
    });
  });

  group('a joint the frame did not analyse', () {
    test('has no clear height, and is not the full storey', () {
      // C1 is solved at 600 mm; C2 is not in the map at all. The old
      // building-wide 700 mm would have given 2.30 m, and a zero-depth beam
      // would have given the whole 3.00 m. Neither is a reading of the frame.
      final r = wallClearHeightAtJoint(
        storeyHeightM: 3.0,
        jointCode: 'C2',
        depthMmByJoint: const <String, double>{'C1': 600},
      );
      expect(r.metres, isNull);
      expect(r.missing, <ClearHeightMissing>[ClearHeightMissing.unanalysed]);
    });

    test('and a frame with no map at all says so in its own word', () {
      final r = wallClearHeightAtJoint(
        storeyHeightM: 3.0,
        jointCode: 'C1',
        depthMmByJoint: null,
      );
      expect(r.metres, isNull);
      expect(r.missing, <ClearHeightMissing>[ClearHeightMissing.frameNotAnalysed]);
    });
  });

  group('a beam as deep as the storey', () {
    test('is refused, not answered with a negative height', () {
      final r = wallClearHeightAtJoint(
        storeyHeightM: 3.0,
        jointCode: 'C1',
        depthMmByJoint: const <String, double>{'C1': 3000},
      );
      expect(r.metres, isNull);
      expect(r.missing,
          <ClearHeightMissing>[ClearHeightMissing.beamDeeperThanStorey]);
    });
  });
}
