// Where walls meet, read off the plan.
//
// cl 6-8-3-3-3 puts concentrated vertical steel at the ends of a wall and at the
// wall intersections, so the plan has to say three things about a wall's end:
// does it meet another end (a corner), does it die into another wall's span (a
// T), or do two walls pass through each other (an X). Before this the topology
// read a drawn outline: a T came out as a loose end and an X left no mark at
// all, which is the most common case in a plan read as the least.
//
// The numbers here are the geometry itself, not a description of it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/plan_topology.dart';

PlanSegment _wall(String id, double x0, double y0, double x1, double y1) =>
    PlanSegment(PlanPoint(x0, y0), PlanPoint(x1, y1), id: id);

/// The joint at one of a wall's own ends, by where it is: a wall has two ends
/// and both are joints, so a test that only counts kinds counts the other end
/// as noise.
PlanJoint _endAt(PlanTopology t, String id, double x, double y) =>
    t.endsOf(id).firstWhere(
          (PlanJoint j) =>
              (j.at.x - x).abs() < 1e-6 && (j.at.y - y).abs() < 1e-6,
          orElse: () => throw StateError('no joint of $id at ($x, $y)'),
        );

void main() {
  test('two ends that meet are a corner, and both walls are named', () {
    final PlanTopology t = analysePlan(<PlanSegment>[
      _wall('W1', 0, 0, 4, 0),
      _wall('W2', 4, 0, 4, 3),
    ]);
    final PlanJoint corner = _endAt(t, 'W1', 4, 0);
    expect(corner.kind, PlanJointKind.corner);
    expect(_endAt(t, 'W2', 4, 0).kind, PlanJointKind.corner);
    // The far ends meet nothing, and the plan says that too.
    expect(_endAt(t, 'W1', 0, 0).kind, PlanJointKind.loose);
    expect(_endAt(t, 'W2', 4, 3).kind, PlanJointKind.loose);
    expect(corner.at.x, closeTo(4.0, 1e-9));
    expect(corner.at.y, closeTo(0.0, 1e-9));
    expect(corner.segmentIds, containsAll(<String>['W1', 'W2']));
  });

  test('a wall that dies into another is a T, not a loose end', () {
    // W2's end lands on W1's span, 0.06 m off the line: inside half a 200 mm
    // wall, so it is that wall's joint and not a gap.
    final PlanTopology t = analysePlan(<PlanSegment>[
      _wall('W1', 0, 0, 6, 0),
      _wall('W2', 3, 0.06, 3, 3),
    ], jointToleranceM: 0.10);
    final PlanJoint tee = _endAt(t, 'W2', 3, 0.06);
    expect(tee.kind, PlanJointKind.tee);
    expect(tee.at.x, closeTo(3.0, 1e-9));
    expect(tee.at.y, closeTo(0.06, 1e-9));
    expect(tee.segmentIds, containsAll(<String>['W1', 'W2']));
    // The wall it dies into does not end there: both ends of W1 are loose.
    expect(
      t.endsOf('W1').map((PlanJoint j) => j.kind),
      everyElement(PlanJointKind.loose),
    );
  });

  test('an end further off than half a wall is loose, and the gap says how far',
      () {
    final PlanTopology t = analysePlan(<PlanSegment>[
      _wall('W1', 0, 0, 6, 0),
      _wall('W2', 3, 0.30, 3, 3),
    ], jointToleranceM: 0.10);
    expect(_endAt(t, 'W2', 3, 0.30).kind, PlanJointKind.loose);
    // What `looseEnds` reports for that end is the nearest other loose END, which is
    // the far end of the same wall 2.7 m away - not the 0.30 m to the line it
    // stopped short of. A gap between ends and a wall missing a wall's face are
    // two different questions, and the joint pass answers the second one.
    final PlanGap gap = t.looseEnds.firstWhere(
      (PlanGap g) => (g.at.x - 3).abs() < 1e-9 && (g.at.y - 0.30).abs() < 1e-9,
    );
    expect(gap.nearestM, closeTo(2.70, 1e-9));
  });

  test('two walls crossing at their middles are an X, and neither one ends',
      () {
    final PlanTopology t = analysePlan(<PlanSegment>[
      _wall('W1', 0, 0, 6, 0),
      _wall('W2', 3, -2, 3, 2),
    ]);
    final List<PlanJoint> crosses =
        t.joints.where((PlanJoint j) => j.kind == PlanJointKind.cross).toList();
    expect(crosses, hasLength(1));
    expect(crosses.single.at.x, closeTo(3.0, 1e-9));
    expect(crosses.single.at.y, closeTo(0.0, 1e-9));
    expect(crosses.single.segmentIds, containsAll(<String>['W1', 'W2']));
    expect(crosses.single.endsOf, isEmpty);
    // A crossing is not at either wall's end, so it is not in endsOf.
    expect(
      t.endsOf('W1').map((PlanJoint j) => j.kind),
      everyElement(PlanJointKind.loose),
    );
    expect(
      t.endsOf('W2').map((PlanJoint j) => j.kind),
      everyElement(PlanJointKind.loose),
    );
  });

  test('two parallel walls 0.15 m apart do not touch', () {
    final PlanTopology t = analysePlan(<PlanSegment>[
      _wall('W1', 0, 0, 6, 0),
      _wall('W2', 0, 0.15, 6, 0.15),
    ], jointToleranceM: 0.10);
    expect(
      t.joints.where((PlanJoint j) => j.kind != PlanJointKind.loose),
      isEmpty,
    );
  });

  test('three ends at one point are a junction, and every wall is named', () {
    final PlanTopology t = analysePlan(<PlanSegment>[
      _wall('W1', 0, 0, 4, 0),
      _wall('W2', 4, 0, 4, 3),
      _wall('W3', 4, 0, 0, -3),
    ]);
    final PlanJoint junction = _endAt(t, 'W1', 4, 0);
    expect(junction.kind, PlanJointKind.junction);
    expect(junction.segmentIds, containsAll(<String>['W1', 'W2', 'W3']));
  });

  test('a closed outline is still read as before: one loop, no loose ends', () {
    final PlanTopology t = analysePlan(<PlanSegment>[
      _wall('W1', 0, 0, 4, 0),
      _wall('W2', 4, 0, 4, 3),
      _wall('W3', 4, 3, 0, 3),
      _wall('W4', 0, 3, 0, 0),
    ]);
    expect(t.loops, hasLength(1));
    expect(t.loops.single.areaM2, closeTo(12.0, 1e-9));
    expect(t.looseEnds, isEmpty);
    expect(t.isClosed, isTrue);
    // Four corners, each named by the two walls that meet there.
    expect(
      t.joints.where((PlanJoint j) => j.kind == PlanJointKind.corner),
      hasLength(4),
    );
  });

  test('a wall that runs into the outline at both ends closes it, and no gap is '
      'reported for either end', () {
    // A 6 x 4 outline with one internal wall across it: the commonest plan
    // there is, and the two ends are both tees.
    final PlanTopology t = analysePlan(<PlanSegment>[
      _wall('S', 0, 0, 6, 0),
      _wall('E', 6, 0, 6, 4),
      _wall('N', 6, 4, 0, 4),
      _wall('W', 0, 4, 0, 0),
      _wall('M', 3, 0, 3, 4),
    ]);
    expect(t.loops.single.areaM2, closeTo(24.0, 1e-9));
    // Both ends of M died into a wall, so nothing meets nothing and the plan
    // is closed. Before this the two tees were read as gaps off the drawing's
    // degree, and a closed plan came out open.
    expect(t.looseEnds, isEmpty);
    expect(t.isClosed, isTrue);
    expect(
      t.endsOf('M').map((PlanJoint j) => j.kind),
      everyElement(PlanJointKind.tee),
    );
    // The wall that receives a tee has no joint at either of its own ends, and
    // it is still one of the walls at that intersection.
    // S's own two corners are joints of S too; the tee is the third.
    expect(t.meetsOf('S').length, 3);
    final PlanJoint tee = t.meetsOf('S')
        .singleWhere((PlanJoint j) => j.kind == PlanJointKind.tee);
    expect(tee.kind, PlanJointKind.tee);
    expect(tee.at.x, closeTo(3.0, 1e-9));
    expect(tee.at.y, closeTo(0.0, 1e-9));
    expect(tee.others('S'), <String>['M']);
    expect(t.endsOf('S').any((PlanJoint j) => j.kind == PlanJointKind.tee),
        isFalse);
  });

  test('a wall that stops in mid air is the only gap, and it is one gap', () {
    final PlanTopology t = analysePlan(<PlanSegment>[
      _wall('S', 0, 0, 6, 0),
      _wall('E', 6, 0, 6, 4),
      _wall('N', 6, 4, 0, 4),
      _wall('W', 0, 4, 0, 0),
      _wall('M', 3, 0, 3, 2),
    ]);
    // One end is a tee and one meets nothing: one gap, at (3.00, 2.00).
    expect(t.looseEnds.length, 1);
    expect(t.looseEnds.single.at.x, closeTo(3.0, 1e-9));
    expect(t.looseEnds.single.at.y, closeTo(2.0, 1e-9));
    expect(t.isClosed, isFalse);
  });

  test('two walls crossing are an X on both of them, at the crossing point', () {
    final PlanTopology t = analysePlan(<PlanSegment>[
      _wall('X1', 1, 2, 5, 2),
      _wall('X2', 3, 1, 3, 3),
    ]);
    final PlanJoint cross = t.meetsOf('X1').single;
    expect(cross.kind, PlanJointKind.cross);
    // The crossing is at (3.00, 2.00): both walls pass through it.
    expect(cross.at.x, closeTo(3.0, 1e-9));
    expect(cross.at.y, closeTo(2.0, 1e-9));
    expect(cross.others('X1'), <String>['X2']);
    expect(cross.others('X2'), <String>['X1']);
    // A crossing is on the wall's length and not at its end: neither wall has
    // an end here, so the end list says nothing about it.
    expect(cross.endsOf, isEmpty);
    expect(t.endsOf('X1').map((PlanJoint j) => j.kind),
        everyElement(PlanJointKind.loose));
    // Each wall's own four ends are loose and each is a gap.
    expect(t.looseEnds.length, 4);
  });

  test('three ends at one point are a junction and every wall is named', () {
    final PlanTopology t = analysePlan(<PlanSegment>[
      _wall('A', 0, 0, 4, 0),
      _wall('B', 4, 0, 4, 3),
      _wall('C', 4, 0, 8, 0),
    ]);
    final PlanJoint junction = _endAt(t, 'A', 4, 0);
    expect(junction.kind, PlanJointKind.junction);
    expect(junction.segmentIds.toSet(), <String>{'A', 'B', 'C'});
    expect(junction.others('B'), <String>['A', 'C']);
    // The junction is not a gap; the three far ends are.
    expect(t.looseEnds.length, 3);
  });
}
