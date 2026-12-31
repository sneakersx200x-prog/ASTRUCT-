// A design has a home, and it can say when it is out of date.
//
// Every consumer used to compute its own copy: the reading, the drawing bridge,
// the takeoff and three screens each called the engine. Two of them could print
// different numbers for one beam and both look right, and nothing in the app
// could tell whether the design a report printed was the design the engineer
// saw. The store gives a design one home in the project and keeps its
// provenance beside it, so "out of date" is a state with a reason rather than a
// number that looks exactly like a current one.
//
// What is proved here: the three states and their reasons, that a design is
// derived data and never marks the project modified, that re-asserting the same
// design changes nothing, and that a record survives the file.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_fingerprint.dart';
import 'package:astruct/engine/results/design_store.dart';

void main() {
  final Map<String, Object?> inputs = <String, Object?>{
    'fcu': 30,
    'fy': 420,
    'span': 5.0,
  };

  DesignRecord record({Map<String, Object?>? over, int? engine}) => DesignRecord(
    inputs: over ?? inputs,
    design: const <String, Object?>{'b': 250, 'h': 600},
    engine: engine ?? kEngineVersion,
  );

  test('an element nobody designed is absent, not a design of zero', () {
    final DesignStore s = DesignStore(Project(name: 'p'));
    final DesignRead r = s.read(DesignFamily.beams, 'beam:x:1,0', inputs: inputs);
    expect(r.status.isAbsent, isTrue);
    expect(r.usable, isNull);
    expect(r.status.key, 'design.absent');
  });

  test('a written design reads back current and usable', () {
    final DesignStore s = DesignStore(Project(name: 'p'));
    expect(s.write(DesignFamily.beams, 'beam:x:1,0', record()), isTrue);
    final DesignRead r = s.read(DesignFamily.beams, 'beam:x:1,0', inputs: inputs);
    expect(r.status.isCurrent, isTrue);
    expect(r.usable, isNotNull);
    expect(r.usable!['h'], 600);
  });

  test('a design is derived: writing it never marks the project modified', () {
    final Project p = Project(name: 'p');
    final DesignStore s = DesignStore(p);
    final DateTime before = p.modified;
    s.write(DesignFamily.beams, 'beam:x:1,0', record());
    expect(p.writeCount, 0, reason: 'a derived write is not an edit');
    expect(p.modified, before);
  });

  test('writing the same design twice touches nothing the second time', () {
    final Project p = Project(name: 'p');
    final DesignStore s = DesignStore(p);
    s.write(DesignFamily.beams, 'beam:x:1,0', record());
    final DateTime stamp = p.modified;
    expect(s.write(DesignFamily.beams, 'beam:x:1,0', record()), isFalse);
    expect(p.modified, stamp);
  });

  test('an input that moved makes the record stale, and it is named', () {
    final DesignStore s = DesignStore(Project(name: 'p'));
    s.write(DesignFamily.beams, 'beam:x:1,0', record());
    final DesignRead r = s.read(
      DesignFamily.beams,
      'beam:x:1,0',
      inputs: <String, Object?>{'fcu': 35, 'fy': 420, 'span': 5.0},
    );
    expect(r.status.isStale, isTrue);
    expect(r.status.movedInputs, <String>['fcu']);
    expect(r.status.key, 'design.stale.inputs');
    expect(r.usable, isNull, reason: 'a stale design is never handed back');
  });

  test('a record from an older engine is stale whatever its inputs say', () {
    final DesignStore s = DesignStore(Project(name: 'p'));
    s.write(
      DesignFamily.beams,
      'beam:x:1,0',
      record(engine: kEngineVersion - 1),
    );
    final DesignRead r = s.read(DesignFamily.beams, 'beam:x:1,0', inputs: inputs);
    expect(r.status.isStale, isTrue);
    expect(r.status.key, 'design.stale.engine');
    expect(r.status.args.length, 2);
  });

  test('a whole family writes once, and a repeat writes nothing', () {
    final Project p = Project(name: 'p');
    final DesignStore s = DesignStore(p);
    final Map<String, DesignRecord> pads = <String, DesignRecord>{
      for (int i = 0; i < 12; i++)
        'col:$i,0': DesignRecord(
          inputs: const <String, Object?>{'q': 150},
          design: <String, Object?>{'B': 2.0 + i},
        ),
    };
    expect(s.writeFamily(DesignFamily.footings, pads).length, 12);
    expect(p.writeCount, 0);
    expect(s.writeFamily(DesignFamily.footings, pads), isEmpty);
    expect(s.readFamily(DesignFamily.footings).length, 12);
  });

  test('a cleared element reads absent and the rest survive', () {
    final DesignStore s = DesignStore(Project(name: 'p'));
    s.writeFamily(DesignFamily.footings, <String, DesignRecord>{
      'col:0,0': record(),
      'col:1,0': record(),
    });
    expect(s.clear(DesignFamily.footings, 'col:0,0'), isTrue);
    expect(
      s.read(DesignFamily.footings, 'col:0,0', inputs: inputs).status.isAbsent,
      isTrue,
    );
    expect(s.readFamily(DesignFamily.footings).length, 1);
  });

  test('a record survives being saved and read back', () {
    final Project p = Project(name: 'p');
    DesignStore(p).write(DesignFamily.beams, 'beam:x:1,0', record());
    final Project again = Project.fromJson(
      (jsonDecode(jsonEncode(p.toJson())) as Map).cast<String, dynamic>(),
    );
    final DesignRead r = DesignStore(again).read(
      DesignFamily.beams,
      'beam:x:1,0',
      inputs: inputs,
    );
    expect(r.status.isCurrent, isTrue);
    expect(r.usable!['b'], 250);
  });

  test('a derived design is not part of the project identity', () {
    final Project a = Project(name: 'a');
    final Project b = Project(name: 'a');
    DesignStore(b).write(DesignFamily.beams, 'beam:x:1,0', record());
    expect(
      projectFingerprint(a),
      projectFingerprint(b),
      reason: 'a design is computed from the inputs, not part of them',
    );
  });

  test('an input still moves the fingerprint', () {
    final Project a = Project(name: 'a');
    final Project b = Project(name: 'a');
    b.setValue('slab', 'fcu', 35);
    expect(
      projectFingerprint(a),
      isNot(projectFingerprint(b)),
      reason: 'the exclusion is for designs, not for everything',
    );
  });

  test('a wall design record does not overwrite the engineer wall inputs', () {
    final Project p = Project(name: 'p');
    p.setValue('walls', 'design', <String, Object?>{
      'w1': <String, Object?>{'barDia': 12},
    });
    DesignStore(p).write(DesignFamily.walls, 'w1', record());
    final Map<String, Object?> design =
        (p.modules['walls']!['design'] as Map).cast<String, Object?>();
    expect((design['w1'] as Map)['barDia'], 12);
    expect(p.modules['walls']!['designResult'], isNotNull);
  });

  test('a record from a newer layout is unreadable, not partly read', () {
    final Project p = Project(name: 'p');
    p.setDerivedValue('beams', kDesignKey, <String, Object?>{
      'beam:x:1,0': <String, Object?>{
        'v': kDesignRecordVersion + 1,
        'engine': kEngineVersion,
        'inputs': inputs,
        'design': const <String, Object?>{'h': 600},
      },
    });
    final DesignRead r = DesignStore(p).read(
      DesignFamily.beams,
      'beam:x:1,0',
      inputs: inputs,
    );
    expect(r.status.isAbsent, isTrue);
  });
}
