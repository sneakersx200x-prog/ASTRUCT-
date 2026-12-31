// A design function whose only caller is a test is a function the app does not
// run, and the suite goes green over it every night.
//
// Found in one evening, all the same shape: `convergeColumnDesign` (the column
// sections were designed on one pass of a frame that was never re-solved),
// `designBeamsOnFrame` (every beam designed on gravity alone while the frame
// path sat finished and unused), `FootingsConfig.coverGoverns`,
// `PanelResult.thicknessVerdict`, `plan_topology`. Each had a test proving it
// worked, and no caller in the app.
//
// The rule: a public function declared in lib/engine/design that a test calls
// must also be called from some lib file other than the one that declares it.
// The set below is the debt measured on this tree: it may only shrink, and a
// new name fails with the name in the message.
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:flutter_test/flutter_test.dart';

/// The names measured on this tree, in a file rather than in this test: a
/// baseline that lives beside the code can be read and argued with, and one
/// buried in a Dart literal cannot.
const String _debtPath = 'test/engine/design_functions_debt.txt';

String _read(File f) => f.readAsStringSync();

int _count(String haystack, String needle) {
  var n = 0;
  var at = haystack.indexOf(needle);
  while (at >= 0) {
    n++;
    at = haystack.indexOf(needle, at + needle.length);
  }
  return n;
}

void main() {
  test('every design function a test calls is reached from lib', () {
    final Map<String, String> declaredIn = <String, String>{};
    for (final FileSystemEntity e in Directory('lib/engine/design')
        .listSync(recursive: true, followLinks: false)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final CompilationUnit unit =
          parseString(content: _read(e), throwIfDiagnostics: false).unit;
      for (final CompilationUnitMember m in unit.declarations) {
        if (m is! FunctionDeclaration) continue;
        final String name = m.name.lexeme;
        if (name.startsWith('_')) continue;
        declaredIn[name] = e.path;
      }
    }

    final Map<String, String> libByPath = <String, String>{};
    for (final FileSystemEntity e
        in Directory('lib').listSync(recursive: true, followLinks: false)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      libByPath[e.path] = _read(e);
    }
    final String testSources = <String>[
      for (final FileSystemEntity e
          in Directory('test').listSync(recursive: true, followLinks: false))
        if (e is File && e.path.endsWith('.dart')) _read(e),
    ].join('\n');

    final List<String> orphans = <String>[];
    for (final MapEntry<String, String> d in declaredIn.entries) {
      final String call = '${d.key}(';
      if (!testSources.contains(call)) continue; // no test: not this rule
      // The declaration itself is one `name(` in its own file. A second one
      // anywhere in lib is a call - inside its own file or another. A helper
      // its own file calls is reached through the app by the function above it,
      // and is not what this test is about.
      final int hits = libByPath.values
          .fold<int>(0, (int a, String src) => a + _count(src, call));
      if (hits <= 1) orphans.add(d.key);
    }
    orphans.sort();
    final Set<String> debt = <String>{
      for (final String line in File(_debtPath).readAsLinesSync())
        if (line.trim().isNotEmpty && !line.trimLeft().startsWith('#'))
          line.trim(),
    };
    final List<String> grown =
        orphans.where((String o) => !debt.contains(o)).toList();
    final List<String> paid = debt.where((String d) => !orphans.contains(d)).toList();
    expect(grown, isEmpty,
        reason: 'design functions a test calls and lib does not '
            '(${orphans.length} today):\n${grown.join('\n')}\n'
            'A function the app never calls is a design the user never gets. '
            'Wire it, or delete it and its test with it.');
    // ignore: avoid_print
    print('design functions called by tests only: ${orphans.length} '
        'against a baseline of ${debt.length}'
        '${paid.isEmpty ? '' : ' · paid off: ${paid.join(', ')}'}');
  });
}
