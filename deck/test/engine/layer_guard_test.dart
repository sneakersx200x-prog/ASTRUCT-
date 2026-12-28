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
// What this guard does NOT hold, written down so a green here is read for what
// it is:
//
//  * `input -> results`, `input -> report` and `input -> screens` are not
//    checked. Rule 2 is about `design/` only, and a file one folder over can
//    reach the same model through `results/` without the guard saying a word.
//  * A design that *writes* the project is a separate test below, and it is
//    approximate: it knows the mutators by name, so a new setter that is not
//    added to its list is invisible.
//  * The drawing test reads imports only. A file that paints through a
//    function it imported from somewhere legal is not seen.
//
// The lesson this file earned the hard way: `seismic_base_shear.dart` was an
// input reaching into a design, and the guard fired on it. Put the same file
// under `design/` and it would have stayed green - `design` may import `input`,
// so the file would have been legal by this guard and still wrong one folder
// over, because it ran the chapter and handed the answer back to an input
// caller. A guard whose green depends on where the file sits is a guard whose
// shape nobody wrote down.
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

/// The design files that write the project today, and what they write.
///
/// Debt, not a target: **this map only ever shrinks.** A line added here is a
/// write nobody fixed, and a map that can grow is a place to hide one. Removing
/// a line is part of fixing it, and the removal is the receipt.
///
/// [writeBeamTorsion] is a writer
/// that lives in `design/torsion/torsion_input.dart`: it reads and writes the
/// line's torque in the project's own module map. It belongs in `input/` or
/// behind a writer the screens hold; it is not this branch's file, so it is
/// recorded here rather than moved.
const _knownDesignWrites = <String, Set<String>>{
  'lib/engine/design/torsion/torsion_input.dart': <String>{
    '.modules.putIfAbsent(kTorsionModule, () =',
  },
};

final _import = RegExp(r"""^\s*(?:import|export)\s+['"]([^'"]+)['"]""",
    multiLine: true);

/// The package's own name. A `package:astruct/engine/design/x.dart` import is
/// the same edge as `../../design/x.dart`, and the guard used to skip it: the
/// check was bypassable by writing the import the other way.
const String _ownPackage = 'package:astruct/';

/// The path an import points at, or null for a library this guard does not
/// follow.
String? _resolvedPath(String dir, String uri) {
  if (uri.startsWith(_ownPackage)) {
    return 'lib/${uri.substring(_ownPackage.length)}';
  }
  if (uri.startsWith('dart:') || uri.startsWith('package:')) return null;
  final parts = <String>[...dir.split('/')];
  for (final seg in uri.split('/')) {
    if (seg == '.' || seg.isEmpty) continue;
    if (seg == '..') {
      if (parts.isNotEmpty) parts.removeLast();
    } else {
      parts.add(seg);
    }
  }
  return parts.join('/');
}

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
        final String? resolved = _resolvedPath(dir, m.group(1)!);
        if (resolved == null) continue;
        final i = resolved.indexOf('/engine/design/');
        if (i >= 0) targets.add(resolved.substring(i + '/engine/'.length));
      }
      if (targets.isNotEmpty) found[f.path] = targets;
    }
    expect(found, _knownInversions,
        reason: 'the layer edge list changed: a fixed edge has to come out of '
            'the list, and a new one has to be fixed rather than added');
  });

  // A design that writes the project is the same inversion as an input that
  // imports a design, and worse: an import shows in the tree, and a write shows
  // in the data, where the next reader finds a value he never entered.
  //
  // This is approximate and named so. It knows the mutators by name, so a new
  // `set*` on [Project] that is not listed here is invisible, and a design that
  // hands the project to a helper which writes it is invisible too. The real
  // fix is a writer capability only `input/` and the screens can construct, and
  // that is a bigger change than a guard.
  test('a design does not write the project', () {
    final _mutator = RegExp(r'\.(setValue|setFramesInDirection)\s*\(');
    final _moduleWrite = RegExp(r'\.modules\b[^;\n]*=(?!=)');
    final found = <String, Set<String>>{};
    for (final f in _dartFiles('lib/engine/design')) {
      final source = f
          .readAsStringSync()
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      final hits = <String>{
        for (final m in _mutator.allMatches(source)) m.group(0)!.trim(),
        for (final m in _moduleWrite.allMatches(source))
          m.group(0)!.trim().replaceAll(RegExp(r'\s+'), ' '),
      };
      if (hits.isNotEmpty) found[f.path] = hits;
    }
    expect(found, _knownDesignWrites,
        reason: 'the design-writes-project list changed: a fixed write has to '
            'come out of the list, and a new one has to be fixed rather than '
            'added');
  });
}
