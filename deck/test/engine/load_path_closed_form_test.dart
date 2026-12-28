// The unit load path, against the geometry it is read from.
//
// A path is the line the unit load walks on the influence line: joints in
// order. `bottomChord` takes the lowest row left to right; `between(a, b)` takes
// every joint on the straight line between two joints, ordered along it, and a
// joint off that line by more than the 1e-6 the engine allows is not on the
// path. All of it is closed form: the answer is the coordinates.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/load_path.dart';
import 'package:astruct/engine/design/frame/truss_model.dart';

/// An 8 m x 3 m truss: three joints on the bottom chord at y = 0, three on the
/// top chord at y = 3, and two joints near the bottom line - one 2 micrometres
/// off it and one 4 micrometres off. The engine's tolerance is a perpendicular
/// distance of 1e-6 m, so both are off the line and neither is on the path.
TrussModel _truss() => TrussModel(
  joints: <TrussJoint>[
    const TrussJoint(0, 0), // 0 bottom
    const TrussJoint(4, 0), // 1 bottom
    const TrussJoint(8, 0), // 2 bottom
    const TrussJoint(0, 3), // 3 top
    const TrussJoint(4, 3), // 4 top
    const TrussJoint(8, 3), // 5 top
    const TrussJoint(2, 2e-6), // 6 2 um off the bottom line
    const TrussJoint(6, 4e-6), // 7 4 um off it
  ],
  members: const <TrussMember>[],
  supports: const <int, TrussSupport>{},
);

void main() {
  test('the bottom chord is the lowest row, left to right', () {
    final LoadPath p = LoadPath.bottomChord(_truss());
    // The lowest row is y = 0 exactly. Joint 6 sits 2e-6 above it, and the
    // row is taken at 1e-6, so it is not on the chord.
    expect(p.joints, <int>[0, 1, 2]);
    expect(p.isEmpty, isFalse);
    expect(p.label, 'الوتر السفلي');
  });

  test('a straight path takes every joint on its line and orders it', () {
    final LoadPath p = LoadPath.between(_truss(), 0, 2);
    // Both near-line joints are 2e-6 and 4e-6 m from the line, and the
    // tolerance is 1e-6 m: the path is the three joints that are on it.
    expect(p.joints, <int>[0, 1, 2]);
  });

  test('a joint off the line by more than the tolerance is not on it', () {
    final LoadPath p = LoadPath.between(_truss(), 0, 2);
    expect(p.joints, isNot(contains(7)));
  });

  test('the path a->b is the path b->a reversed', () {
    final LoadPath a = LoadPath.between(_truss(), 0, 2);
    final LoadPath b = LoadPath.between(_truss(), 2, 0);
    expect(b.joints, a.joints.reversed.toList());
  });

  test('a path needs two joints', () {
    expect(LoadPath.between(_truss(), 1, 1).isEmpty, isTrue);
    expect(LoadPath.between(_truss(), -1, 2).isEmpty, isTrue);
    expect(LoadPath.between(_truss(), 0, 99).isEmpty, isTrue);
    expect(const LoadPath(<int>[3]).isEmpty, isTrue);
    expect(const LoadPath(<int>[]).describe(TrussModel(
      joints: <TrussJoint>[],
      members: <TrussMember>[],
      supports: <int, TrussSupport>{},
    )), 'unit load path: —');
  });

  test('the paper line names both ends to two decimals', () {
    final LoadPath p = LoadPath.between(_truss(), 0, 2);
    expect(p.describe(_truss()), 'unit load path: from (0.00, 0.00) to (8.00, 0.00)');
  });
}
