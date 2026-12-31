// What a family's design was computed from, named key by key.
//
// A stored design that carries no provenance cannot say it is out of date: an
// old number looks exactly like a current one. So each family keeps one
// snapshot of the inputs its engine read, and each record keeps the hash of the
// snapshot it was computed under plus its own numbers.
//
// The snapshot is per family, not per element, because most of what a design
// reads is the building: the grades live in the `slab` module and every family
// designs on them, so a copy in every record would be the building's inputs
// stored forty times over, and a grade change would rewrite all forty to say
// the same thing. One snapshot says `slab.fcu` once, by name.
//
// The list below is a claim, and it is tested in both directions: a key in a
// family's snapshot that moves must make that family stale, and a key in a
// module the family does not read must leave it current. The second half is the
// one that matters. A snapshot that is too generous never shows a wrong number,
// it shows every design stale on every edit - and then a reader learns to
// ignore the word, which is worse than not having it.
import '../input/project/project.dart';
import 'design_store.dart';

/// A whole module: every key it holds, present or future.
const String _all = '*';

/// The keys each family's design is computed from, as module -> keys.
///
/// Where a family reads a module's whole contents the entry is [_all]: the
/// module is that family's own inputs, and a key added to it later must count
/// as a change without anyone remembering to come back here.
const Map<DesignFamily, Map<String, List<String>>> _inputsOf =
    <DesignFamily, Map<String, List<String>>>{
      // The materials are the slab module: materialsReadiness reads slab.fcu,
      // slab.fy and slab.barDia (project_inputs.dart:392), so every family
      // designs on them and every family's snapshot carries them.
      DesignFamily.slab: <String, List<String>>{
        'slab': <String>[_all],
        'cover': <String>['slab'],
        'loads': <String>[_all],
        'model': <String>[
          'xSpans',
          'ySpans',
          'floors',
          'storeyHeights',
          'slabThicknessM',
          'slabOnGround',
          'beamWidthM',
          'columnSideM',
          'beams',
          'columns',
        ],
      },
      DesignFamily.beams: <String, List<String>>{
        'beam': <String>[_all],
        'slab': <String>[_all],
        'cover': <String>['beam'],
        'loads': <String>[_all],
        'model': <String>[
          'xSpans',
          'ySpans',
          'floors',
          'storeyHeights',
          'beamWidthM',
          'columnSideM',
          'beams',
          'columns',
        ],
      },
      DesignFamily.columns: <String, List<String>>{
        'column': <String>[_all],
        'frame': <String>[_all],
        'slab': <String>[_all],
        'cover': <String>['column'],
        'model': <String>[
          'xSpans',
          'ySpans',
          'floors',
          'storeyHeights',
          'beamWidthM',
          'columnSideM',
          'beams',
          'columns',
        ],
      },
      DesignFamily.footings: <String, List<String>>{
        // footingsConfigOf (footings_for_3d.dart:91) reads these eight.
        'footings': <String>[_all],
        'soil': <String>[_all],
        'column': <String>[_all],
        'frame': <String>[_all],
        'slab': <String>[_all],
        'cover': <String>[_all],
        'model': <String>[
          'xSpans',
          'ySpans',
          'floors',
          'storeyHeights',
          'beamWidthM',
          'columnSideM',
          'beams',
          'columns',
        ],
      },
      DesignFamily.pileCaps: <String, List<String>>{
        'pileCap': <String>[_all],
        'column': <String>[_all],
        'slab': <String>[_all],
        'cover': <String>[_all],
        'model': <String>[
          'xSpans',
          'ySpans',
          'floors',
          'storeyHeights',
          'columnSideM',
          'columns',
        ],
      },
      DesignFamily.stairs: <String, List<String>>{
        'stair': <String>[_all],
        'slab': <String>[_all],
        'cover': <String>['stair'],
        'loads': <String>[_all],
        'model': <String>[
          'xSpans',
          'ySpans',
          'floors',
          'storeyHeights',
          'stairI',
          'stairJ',
        ],
      },
      DesignFamily.tieBeams: <String, List<String>>{
        'slab': <String>[_all],
        'column': <String>[_all],
        'footings': <String>[_all],
        'cover': <String>[_all],
        'model': <String>[
          'xSpans',
          'ySpans',
          'floors',
          'storeyHeights',
          'columnSideM',
          'columns',
        ],
      },
      // The wall inputs are his, and they live at `walls.design`; the wall
      // family's snapshot is that key, not the whole module, because the
      // module also holds this family's derived records.
      DesignFamily.walls: <String, List<String>>{
        'walls': <String>['design'],
        'slab': <String>[_all],
        'cover': <String>[_all],
        'loads': <String>[_all],
        'model': <String>[
          'xSpans',
          'ySpans',
          'floors',
          'storeyHeights',
          'beamWidthM',
          'columnSideM',
        ],
      },
    };

/// The inputs a family's design is computed from, as `module.key` -> value.
///
/// Keys the project does not hold are left out rather than written as null: an
/// empty field and a field holding nothing are the same to a design, and a
/// snapshot full of nulls would make every record look stale the first time a
/// value is entered. A key that is entered later appears in the map, and
/// [movedInputsBetween] sees it because it compares the union of the keys.
Map<String, Object?> familySnapshot(Project project, DesignFamily family) {
  final Map<String, Object?> out = <String, Object?>{};
  final Map<String, List<String>> spec =
      _inputsOf[family] ?? const <String, List<String>>{};
  for (final MapEntry<String, List<String>> e in spec.entries) {
    final Map<String, dynamic>? module = project.modules[e.key];
    if (module == null) continue;
    if (e.value.length == 1 && e.value.first == _all) {
      for (final MapEntry<String, dynamic> k in module.entries) {
        // A family's own derived records are never its inputs: that would make
        // every family stale the moment it stored anything.
        if (DesignFamily.isDerivedKey(e.key, k.key)) continue;
        out['${e.key}.${k.key}'] = k.value;
      }
      continue;
    }
    for (final String key in e.value) {
      if (module.containsKey(key)) out['${e.key}.$key'] = module[key];
    }
  }
  return out;
}

/// The keys whose value differs between two snapshots, sorted.
///
/// Named, not counted: "this design is out of date" tells a reader nothing he
/// can act on, and "slab.fcu moved" tells him which field to look at.
List<String> movedInputsBetween(
  Map<String, Object?> before,
  Map<String, Object?> after,
) {
  final Set<String> keys = <String>{...before.keys, ...after.keys};
  final List<String> moved = <String>[
    for (final String k in keys)
      if (!sameValue(before[k], after[k])) k,
  ];
  moved.sort();
  return moved;
}

/// A short stable string for a snapshot: what a record stores instead of a copy
/// of the inputs it was computed under.
String snapshotHash(Map<String, Object?> snapshot) {
  final List<String> keys = snapshot.keys.toList()..sort();
  final StringBuffer buffer = StringBuffer();
  for (final String k in keys) {
    buffer.write(k);
    buffer.write('=');
    buffer.write(_encode(snapshot[k]));
    buffer.write(';');
  }
  return buffer.toString().hashCode.toRadixString(16);
}

String _encode(Object? v) {
  if (v is Map) {
    final List<String> keys = <String>[for (final Object? k in v.keys) '$k']
      ..sort();
    return '{${keys.map((String k) => '$k:${_encode(v[k])}').join(',')}}';
  }
  if (v is List) return '[${v.map(_encode).join(',')}]';
  return '$v';
}
