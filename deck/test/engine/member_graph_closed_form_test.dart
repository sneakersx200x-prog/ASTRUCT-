// The member graph: what the plan drew, and where a member ends on nothing.
//
// A member end is on a column when it is within 5 cm of it - the engine's own
// tolerance, below what a finger means and above what a snapped point misses by
// - and a member end that is not is a gap with its coordinates. Both are closed
// form: the answer is a count and a distance.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/member_graph.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

BuildingModel _model({List<DrawnBeam>? drawn}) {
  final Project project = Project(name: 'graph');
  project.put(StorageKey.slabFcu, 30);
  project.put(StorageKey.slabFy, 400);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5],
    ySpans: const <double>[6],
    floors: 2,
    drawnBeams: drawn,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

void main() {
  test('no member drawn is no graph, not an empty one', () {
    expect(memberGraph(_model()), isNull);
    expect(memberGraph(_model(drawn: const <DrawnBeam>[])), isNull);
  });

  test('a member between two columns is connected, and its length is its own',
      () {
    final MemberGraph g = memberGraph(
      _model(
        drawn: const <DrawnBeam>[
          DrawnBeam(id: 'B1', x0: 0, y0: 0, x1: 5, y1: 0),
        ],
      ),
    )!;
    expect(g.members, hasLength(1));
    expect(g.members.single.connected, isTrue);
    expect(g.members.single.lengthM, 5);
    expect(g.gaps, isEmpty);
    expect(g.complete, isTrue);
    expect(g.reachedColumns, hasLength(2));
  });

  test('an end 6 cm off the column is a gap, an end 5 cm off is on it', () {
    // The tolerance is 0.05 m and the test is `<=`, so 5 cm is on the column
    // and 6 cm is not.
    final MemberGraph on = memberGraph(
      _model(
        drawn: const <DrawnBeam>[
          DrawnBeam(id: 'B1', x0: 0, y0: 0, x1: 5.05, y1: 0),
        ],
      ),
    )!;
    expect(on.gaps, isEmpty);
    expect(on.members.single.connected, isTrue);

    final MemberGraph off = memberGraph(
      _model(
        drawn: const <DrawnBeam>[
          DrawnBeam(id: 'B2', x0: 0, y0: 0, x1: 5.06, y1: 0),
        ],
      ),
    )!;
    expect(off.gaps, hasLength(1));
    expect(off.gaps.single.member, 'B2');
    expect(off.gaps.single.atStart, isFalse);
    expect(off.gaps.single.x, 5.06);
    expect(off.members.single.connected, isFalse);
    expect(off.complete, isFalse);
    // Only the column the member does reach is a reached column.
    expect(off.reachedColumns, hasLength(1));
  });

  test('the length is the drawn length, not the snapped one', () {
    final MemberGraph g = memberGraph(
      _model(
        drawn: const <DrawnBeam>[
          DrawnBeam(id: 'B3', x0: 0, y0: 0, x1: 5.06, y1: 0),
        ],
      ),
    )!;
    expect(g.members.single.lengthM, closeTo(5.06, 1e-12));
  });

  test('a column with no member on it is not a reached column', () {
    final MemberGraph g = memberGraph(
      _model(
        drawn: const <DrawnBeam>[
          DrawnBeam(id: 'B1', x0: 0, y0: 0, x1: 5, y1: 0),
        ],
      ),
    )!;
    // Two bays by one bay is six columns; the member touches two of them.
    expect(g.columns, hasLength(6));
    expect(g.reachedColumns, hasLength(2));
  });
}
