// A design has a home, it can say when it is out of date, and it says which
// field moved.
//
// Every consumer used to compute its own copy: the reading, the drawing bridge,
// the takeoff and three screens each called the engine. Two of them could print
// different numbers for one beam and both look right, and nothing in the app
// could tell whether the design a report printed was the design the engineer
// saw. The store gives a design one home in the project and keeps its
// provenance beside it.
//
// The provenance is split in two, and the split is the point. What a design
// reads is mostly the building - the grades, the grid, the loads - so that half
// is stored once per family as a snapshot, and each record carries its hash.
// What differs per element is the record's own numbers. A change to the
// building names the building's field (`slab.fcu`) for every record; a change
// to one beam's span moves that beam and leaves the others exactly where they
// were. An `own` that carried a key which does not change the design would mark
// every element stale on every edit, which is the same defect as an input set
// that claims everything, one level down.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_fingerprint.dart';
import 'package:astruct/engine/results/design_inputs.dart';
import 'package:astruct/engine/results/design_store.dart';

void main() {
  final Map<String, Object?> snapshot = <String, Object?>{
    'slab.fcu': 30,
    'slab.fy': 420,
    'model.xSpans': <double>[5.0, 5.0],
  };
  final String hash = snapshotHash(snapshot);

  DesignRecord record({
    String? shared,
    Map<String, Object?> own = const <String, Object?>{'span': 5.0},
    int? engine,
  }) => DesignRecord(
    shared: shared ?? hash,
    own: own,
    design: const <String, Object?>{'b': 250, 'h': 600},
    engine: engine ?? kEngineVersion,
  );

  /// A project whose snapshot the store has already written.
  DesignStore stored({Map<String, Object?>? withSnapshot}) {
    final Project p = Project(name: 'p');
    final DesignStore s = DesignStore(p);
    s.writeSnapshot(DesignFamily.beams, withSnapshot ?? snapshot);
    return s;
  }

  test('an element nobody designed is absent, not a design of zero', () {
    final DesignStore s = stored();
    final DesignRead r = s.read(
      DesignFamily.beams,
      'beam:x:1,0',
      snapshot: snapshot,
    );
    expect(r.status.isAbsent, isTrue);
    expect(r.usable, isNull);
    expect(r.status.key, 'design.absent');
  });

  test('a written design reads back current and usable', () {
    final DesignStore s = stored();
    expect(s.write(DesignFamily.beams, 'beam:x:1,0', record()), isTrue);
    final DesignRead r = s.read(
      DesignFamily.beams,
      'beam:x:1,0',
      snapshot: snapshot,
      own: const <String, Object?>{'span': 5.0},
    );
    expect(r.status.isCurrent, isTrue);
    expect(r.usable, isNotNull);
    expect(r.usable!['h'], 600);
  });

  test('a design is derived: writing it never marks the project modified', () {
    final Project p = Project(name: 'p');
    final DesignStore s = DesignStore(p);
    final DateTime before = p.modified;
    s.write(DesignFamily.beams, 'beam:x:1,0', record());
    s.writeSnapshot(DesignFamily.beams, snapshot);
    expect(p.writeCount, 0, reason: 'a derived write is not an edit');
    expect(p.modified, before);
  });

  test('writing the same design twice touches nothing the second time', () {
    final DesignStore s = stored();
    s.write(DesignFamily.beams, 'beam:x:1,0', record());
    final DateTime stamp = s.project.modified;
    expect(s.write(DesignFamily.beams, 'beam:x:1,0', record()), isFalse);
    expect(s.writeSnapshot(DesignFamily.beams, snapshot), isFalse);
    expect(s.project.modified, stamp);
  });

  test('a building input that moved names the field, for every record', () {
    final DesignStore s = stored();
    s.write(DesignFamily.beams, 'beam:x:1,0', record());
    final DesignRead r = s.read(
      DesignFamily.beams,
      'beam:x:1,0',
      snapshot: <String, Object?>{
        'slab.fcu': 35,
        'slab.fy': 420,
        'model.xSpans': <double>[5.0, 5.0],
      },
    );
    expect(r.status.isStale, isTrue);
    expect(r.status.movedInputs, <String>['slab.fcu']);
    expect(r.status.key, 'design.stale.inputs');
    expect(r.usable, isNull, reason: 'a stale design is never handed back');
  });

  test('one beam span moving leaves every other beam exactly where it was', () {
    // The test that signs this design off. Not "little movement" - none.
    final DesignStore s = stored();
    s.write(DesignFamily.beams, 'beam:x:1,0', record(own: <String, Object?>{'span': 5.0}));
    s.write(DesignFamily.beams, 'beam:x:1,1', record(own: <String, Object?>{'span': 5.0}));
    s.write(DesignFamily.beams, 'beam:y:2,0', record(own: <String, Object?>{'span': 4.0}));
    // The first span is entered differently; nothing else is touched.
    final DesignRead moved = s.read(
      DesignFamily.beams,
      'beam:x:1,0',
      snapshot: snapshot,
      own: const <String, Object?>{'span': 6.0},
    );
    expect(moved.status.isStale, isTrue);
    expect(moved.status.movedInputs, <String>['own.span']);
    for (final (String key, double span) in <(String, double)>[
      ('beam:x:1,1', 5.0),
      ('beam:y:2,0', 4.0),
    ]) {
      final DesignRead other = s.read(
        DesignFamily.beams,
        key,
        snapshot: snapshot,
        own: <String, Object?>{'span': span},
      );
      expect(other.status.isCurrent, isTrue, reason: '$key must not move');
    }
  });

  test('a record from an older engine is stale whatever its inputs say', () {
    final DesignStore s = stored();
    s.write(
      DesignFamily.beams,
      'beam:x:1,0',
      record(engine: kEngineVersion - 1),
    );
    final DesignRead r = s.read(
      DesignFamily.beams,
      'beam:x:1,0',
      snapshot: snapshot,
      own: const <String, Object?>{'span': 5.0},
    );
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
          shared: hash,
          design: <String, Object?>{'B': 2.0 + i},
        ),
    };
    expect(s.writeFamily(DesignFamily.footings, pads).length, 12);
    expect(p.writeCount, 0);
    expect(s.writeFamily(DesignFamily.footings, pads), isEmpty);
    expect(s.readFamily(DesignFamily.footings).length, 12);
  });

  test('a cleared element reads absent and the rest survive', () {
    final DesignStore s = stored();
    s.writeFamily(DesignFamily.footings, <String, DesignRecord>{
      'col:0,0': record(),
      'col:1,0': record(),
    });
    expect(s.clear(DesignFamily.footings, 'col:0,0'), isTrue);
    expect(
      s.read(DesignFamily.footings, 'col:0,0', snapshot: snapshot).status.isAbsent,
      isTrue,
    );
    expect(s.readFamily(DesignFamily.footings).length, 1);
  });

  test('a record survives being saved and read back', () {
    final Project p = Project(name: 'p');
    final DesignStore s = DesignStore(p);
    s.writeSnapshot(DesignFamily.beams, snapshot);
    s.write(DesignFamily.beams, 'beam:x:1,0', record());
    final Project again = Project.fromJson(
      (jsonDecode(jsonEncode(p.toJson())) as Map).cast<String, dynamic>(),
    );
    final DesignRead r = DesignStore(again).read(
      DesignFamily.beams,
      'beam:x:1,0',
      snapshot: snapshot,
      own: const <String, Object?>{'span': 5.0},
    );
    expect(r.status.isCurrent, isTrue);
    expect(r.usable!['b'], 250);
  });

  test('a derived design is not part of the project identity', () {
    final Project a = Project(name: 'a');
    final Project b = Project(name: 'a');
    final DesignStore s = DesignStore(b);
    s.writeSnapshot(DesignFamily.beams, snapshot);
    s.write(DesignFamily.beams, 'beam:x:1,0', record());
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
        'shared': hash,
        'own': const <String, Object?>{},
        'design': const <String, Object?>{'h': 600},
      },
    });
    final DesignRead r = DesignStore(p).read(
      DesignFamily.beams,
      'beam:x:1,0',
      snapshot: snapshot,
    );
    expect(r.status.isAbsent, isTrue);
  });
}
