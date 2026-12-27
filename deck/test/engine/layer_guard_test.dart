// The layers, kept the way they were laid out.
//
// The engine tree is three layers: `input/` holds the values the models read
// and the tools they share, `design/` holds the models that produce results,
// `results/` holds the shapes they hand back. Two rules hold the shape:
//
//  1. Nothing under `lib/engine` draws. No Flutter, no material library, no
//     dart:ui. The moment an engine imports a widget it can only run inside a
//     screen, which is what made the old tree impossible to carry across.
//  2. A model reads `input/`, never the other way round. An input that imports
//     a design is an input that cannot be handed to a test on its own.
//
// The second rule is not yet true everywhere. The list below is the debt: the
// exact edges that still point the wrong way, named so the number can only go
// down. A new one fails the test, and so does a fixed one that is left in the
// list - removing a line here is part of fixing it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The input files that still import a design, with the design file they take.
const _knownInversions = <String, Set<String>>{
  // What is left is one kind of edge, not nine: a project object that stores a
  // type the design engine defines - `LoadsInputs` from the loads engine, the
  // wind and seismic input classes, the combined footing's. The object is an
  // input and the class is a design's, so the class belongs in `input/` beside
  // the values it holds. Moving those four classes is the next cut; until then
  // these five lines are the whole of the debt.
  // The load model is the one that reads a design for a single function:
  // referenceLoadsInputs, the sheet's own reference set, which the engine owns.
  'lib/engine/input/loads/load_model.dart': {'design/loads/loads_engine.dart'},
  'lib/engine/input/project/combined_footing_project.dart': {
    'design/foundation/combined_footing_engine.dart',
  },
  'lib/engine/input/project/seismic_project.dart': {
    'design/seismic/seismic_engine.dart',
  },
  'lib/engine/input/project/wind_project.dart': {
    'design/wind/wind_engine.dart',
    'design/wind/wind_special.dart',
  },
};

final _import = RegExp(r"""^\s*(?:import|export)\s+['"]([^'"]+)['"]""",
    multiLine: true);

Iterable<File> _dartFiles(String dir) => Directory(dir)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'));

void main() {
  test('nothing in the engine tree draws', () {
    final leaks = <String>[];
    for (final f in _dartFiles('lib/engine')) {
      for (final m in _import.allMatches(f.readAsStringSync())) {
        final uri = m.group(1)!;
        if (uri.startsWith('package:flutter') ||
            uri.startsWith('package:material_ui') ||
            uri.startsWith('dart:ui')) {
          leaks.add('${f.path}: $uri');
        }
      }
    }
    expect(leaks, isEmpty, reason: 'the engine tree draws:\n${leaks.join('\n')}');
  });

  test('an input does not reach into a design', () {
    final found = <String, Set<String>>{};
    for (final f in _dartFiles('lib/engine/input')) {
      final dir = f.path.substring(0, f.path.lastIndexOf('/'));
      final targets = <String>{};
      for (final m in _import.allMatches(f.readAsStringSync())) {
        final uri = m.group(1)!;
        if (uri.startsWith('dart:') || uri.startsWith('package:')) continue;
        final parts = <String>[...dir.split('/')];
        for (final seg in uri.split('/')) {
          if (seg == '.' || seg.isEmpty) continue;
          if (seg == '..') {
            if (parts.isNotEmpty) parts.removeLast();
          } else {
            parts.add(seg);
          }
        }
        final resolved = parts.join('/');
        final i = resolved.indexOf('/engine/design/');
        if (i >= 0) targets.add(resolved.substring(i + '/engine/'.length));
      }
      if (targets.isNotEmpty) found[f.path] = targets;
    }
    expect(found, _knownInversions,
        reason: 'the layer edge list changed: a fixed edge has to come out of '
            'the list, and a new one has to be fixed rather than added');
  });
}
