// A wall the engine designs is concrete in the bill.
//
// The wall has had its own page since it could be designed, and the bill has
// counted the brick that fills a wall since the masonry section existed. The
// wall itself - its run times its own thickness times its own height - was on
// that page and in no total, so a document an engineer prices work from left
// out every wall on the building.
//
// These hold the two things that stop it happening again:
//
//   * a project with a wall counts that wall's concrete, and counts exactly it:
//     every other part of the bill is the same number it was;
//   * a project with no wall says so on the part rather than printing a zero.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/project_reading.dart';

/// One drawn wall, 4.0 m long, 200 mm thick, 3.0 m high: 2.40 m3.
void _drawOneWall(Project p) {
  p.modules['walls'] = <String, dynamic>{
    'rows': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'W1',
        'x0': 0.0,
        'y0': 0.0,
        'x1': 4.0,
        'y1': 0.0,
        't': 200.0,
        'h': 3000.0,
        'level': 0,
      },
    ],
    'ka': 0.8,
    'cbd': 0.85,
    'dc': 16.0,
    'verticalBarMm': 12.0,
    'verticalSpacingMm': 200.0,
    'horizontalBarMm': 12.0,
    'horizontalSpacingMm': 200.0,
    'rhoPct': 0.25,
    'design': <String, dynamic>{
      'W1': <String, dynamic>{
        'lf': 2860.0,
        'k': 1.0,
        'support': 1.0,
        'bracing': 1.0,
      },
    },
    'loads': <String, dynamic>{
      'W1': <String, dynamic>{
        'qU': 300.0,
        'pu': 200.0,
        'm2': 150.0,
        'm1': 150.0,
        'seismic': false,
      },
    },
  };
}

ConcreteQuantities _bill(Project p) {
  final BuildingModel m = modelFor3D(p)!;
  final ProjectReading r = ProjectReading.read(project: p, model: m);
  return ConcreteQuantities.of(
    model: m,
    columns: r.columns!,
    footings: r.footings!,
    tieBeams: r.tieBeams,
    walls: r.walls,
  );
}

ConcretePart _partOf(List<ConcretePart> parts, String id) {
  for (final ConcretePart p in parts) {
    if (p.id == id) return p;
  }
  fail('the bill has no part called $id');
}

Map<String, double?> _steelLines(Project p) {
  final BuildingModel m = modelFor3D(p)!;
  final ProjectReading r = ProjectReading.read(project: p, model: m);
  final QuantitySection? steel = r.board?.sectionById('steel');
  return <String, double?>{
    for (final QuantityLine l in steel?.lines ?? const <QuantityLine>[])
      if (!l.isDetail) l.id: l.amount,
  };
}

void main() {
  test('a wall on a project whose beams are not designed refuses, it does not '
      'crash', () {
    final Project p = referenceProject();
    _drawOneWall(p);
    // The loads are withdrawn, so no beam line carries a design. The wall's
    // column bar comes from the frame, and the frame refuses to solve a
    // building whose beams are not designed: that is a fact about this
    // project, and the reading has to carry it as a sentence, not throw.
    for (final String k in <String>[
      'live',
      'roofLive',
      'finishes',
      'plaster',
      'partitions',
      'extra',
      'roofFinishes',
    ]) {
      p.clear('loads', k);
    }
    final BuildingModel m = modelFor3D(p)!;
    final ProjectReading r = ProjectReading.read(project: p, model: m);
    expect(
      r.walls,
      isEmpty,
      reason: 'a wall was designed on a project the frame refused to solve',
    );
    expect(
      r.wallRefusals,
      isNotEmpty,
      reason: 'the wall was refused with no reason: a page with no wall and no '
          'sentence is a wall that vanished',
    );
    expect(
      r.wallRefusals.first,
      contains('beam line'),
      reason: 'the refusal does not name what stopped it: '
          '${r.wallRefusals.first}',
    );
  });

  test('a wall the engine designs is steel in the bill, and the waste follows',
      () {
    final Project plain = referenceProject();
    final Project withWall = referenceProject();
    _drawOneWall(withWall);

    final Map<String, double?> before = _steelLines(plain);
    final Map<String, double?> after = _steelLines(withWall);

    expect(
      after['steel_walls'],
      closeTo(265.37, 0.5),
      reason: 'the wall the fixture draws weighs 265.37 kg of bars and the '
          'bill says ${after['steel_walls']}',
    );
    // Every family that is not the wall is the number it was.
    for (final String id in before.keys) {
      if (id == 'steel_walls' || id == 'steel_waste' || id == 'steel_total') {
        continue;
      }
      expect(
        after[id],
        before[id],
        reason: 'the family $id moved when a wall was drawn: '
            '${before[id]} -> ${after[id]}',
      );
    }
    // The allowance is a share of the measured items, so the wall's steel
    // brings its own share with it and the total moves by more than the bars.
    final double wallKg = after['steel_walls']!;
    final double moved = (after['steel_total'] ?? 0) - (before['steel_total'] ?? 0);
    expect(
      moved,
      greaterThan(wallKg),
      reason: 'the wall steel joined the total and its waste did not',
    );
    expect(
      (after['steel_waste'] ?? 0) - (before['steel_waste'] ?? 0),
      closeTo(moved - wallKg, 0.01),
      reason: 'the total moved by something other than the wall and its waste',
    );
  });

  test('a wall the engine designs is concrete in the bill, and only it moves',
      () {
    final Project plain = referenceProject();
    final Project withWall = referenceProject();
    _drawOneWall(withWall);

    final ConcreteQuantities before = _bill(plain);
    final ConcreteQuantities after = _bill(withWall);

    final ConcretePart wall = _partOf(after.parts, 'walls');
    expect(
      wall.volumeM3,
      closeTo(2.40, 0.001),
      reason: '4.0 m x 0.200 m x 3.0 m is 2.40 m3, and the part says '
          '${wall.volumeM3}',
    );

    // Every other part is the same number it was: the door that let the walls
    // in must not have moved anything else. The walls part is in the bill
    // either way - it is the part that says "no wall" on a building without
    // one - so the lines are the same lines and only the number is new.
    expect(
      after.parts.length,
      before.parts.length + 1,
      reason: 'drawing a wall did not add its line to the bill',
    );
    for (final ConcretePart b in before.parts) {
      if (b.id == 'walls') continue; // the one part this test moves
      final ConcretePart a = _partOf(after.parts, b.id);
      expect(
        a.volumeM3,
        b.volumeM3,
        reason: 'the part ${b.id} moved when a wall was drawn: '
            '${b.volumeM3} -> ${a.volumeM3}',
      );
    }
    expect(
      after.totalM3 - before.totalM3,
      closeTo(2.40, 0.001),
      reason: 'the total moved by something other than the wall',
    );
  });

  test('a building with no wall keeps the bill it had, and counts no zero', () {
    final ConcreteQuantities bill = _bill(referenceProject());
    for (final ConcretePart p in bill.parts) {
      expect(
        p.id,
        isNot('walls'),
        reason: 'a building with no wall was given a walls line: the bill it '
            'had is the bill it should still have',
      );
    }
  });
}
