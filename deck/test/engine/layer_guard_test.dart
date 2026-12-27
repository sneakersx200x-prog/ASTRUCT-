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
  // Empty, and it stays empty. Every input that reached into a design has been
  // cut: the shared rules went to input/tools, the verdict state to results/,
  // the input classes and their enums to input/ beside the values they hold,
  // and the one design() convenience a project object carried became an
  // extension on the design side. A line appearing here again is a new
  // inversion, and the fix is to move the class rather than to add it.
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
