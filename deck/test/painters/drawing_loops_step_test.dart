// Every loop that steps by a number is on the guard, or it is in the log.
//
// A loop whose step comes from the design - a bar spacing, a hatch pitch, a
// panel size, a page count - can be handed zero, and a loop that never ends
// leaves nothing behind: no exception, no message, a screen standing still. The
// stair's section and detail were exactly that, and the census found nineteen
// more in the plate writers, the plan canvas and the reports.
//
// The guard is `engine/input/tools/drawing_steps.dart`: the walk has to advance,
// and the walk has to stop. This test reads the whole of `lib/`, finds every
// loop whose step is not a literal number and not a walk, and holds it against
// `drawing_loops.txt`. A loop in the tree and not in the log fails; an entry in
// the log that is no longer in the tree fails too, so the log cannot go stale.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The guard itself: its own walk steps by its own argument, and a walk that
/// checks a step is not a loop that needs checking.
bool _isGuard(String path) => path.endsWith('report/sheet_steps.dart');

/// `for (init; cond; incr)` split into its three parts.
final RegExp _forHeader = RegExp(r'for\s*\(([^;]*);([^;]*);([^)]*)\)');

/// A step written into the code: 5, 4.2, 0.02. Not a variable.
final RegExp _literal = RegExp(r'^[0-9]+(\.[0-9]+)?$');

final RegExp _ident = RegExp(r'[A-Za-z_]\w*');

/// One loop that steps by a number, and whether it is on the guard.
class _Loop {
  _Loop(this.path, this.line, this.step, this.guarded);

  final String path;
  final int line;
  final String step;
  final bool guarded;

  /// The key the log uses: the file, the step, and which of the loops with that
  /// step in that file this is. A line number would move every time a comment
  /// above it is edited; the step and its order do not.
  String get key => '$path\t$step\t#$nth';
  int nth = 1;
}

List<_Loop> _loopsInTree() {
  final List<_Loop> out = <_Loop>[];
  final List<String> files = <String>[
    for (final FileSystemEntity e
        in Directory('lib').listSync(recursive: true))
      if (e is File && e.path.endsWith('.dart') && !_isGuard(e.path)) e.path,
  ]..sort();
  for (final String path in files) {
    final List<String> lines = File(path).readAsLinesSync();
    for (int i = 0; i < lines.length; i++) {
      final String s = lines[i].trim();
      if (s.startsWith('//')) continue;
      String cond;
      String incr = '';
      if (s.startsWith('for (')) {
        final RegExpMatch? m = _forHeader.firstMatch(s);
        if (m == null) continue;
        cond = m.group(2) ?? '';
        incr = m.group(3) ?? '';
      } else if (s.startsWith('while (')) {
        cond = s.substring('while ('.length);
      } else {
        continue;
      }
      // The body: to the closing brace at the loop's own indentation.
      final int indent = lines[i].length - lines[i].trimLeft().length;
      final StringBuffer body = StringBuffer();
      for (int j = i + 1; j < lines.length && j - i <= 60; j++) {
        final String t = lines[j];
        if (t.trim() == '}' &&
            t.length - t.trimLeft().length == indent) {
          break;
        }
        body.writeln(t);
      }
      String? step;
      final RegExpMatch? m = RegExp(r'\+=\s*([^);]+)').firstMatch(incr);
      if (m != null && !_literal.hasMatch(m.group(1)!.trim())) {
        step = m.group(1)!.trim();
      }
      if (step == null) {
        final Set<String> inCondition =
            _ident.allMatches(cond).map((RegExpMatch m) => m.group(0)!).toSet();
        for (final RegExpMatch mv
            in RegExp(r'([A-Za-z_]\w*)\s*\+=\s*([^;]+);').allMatches(body.toString())) {
          if (inCondition.contains(mv.group(1)) &&
              !_literal.hasMatch(mv.group(2)!.trim())) {
            step = mv.group(2)!.trim();
            break;
          }
        }
      }
      if (step == null) continue;
      final bool guarded = s.contains('walkSteps') ||
          s.contains('walkIndices') ||
          s.contains('stepsAcross');
      out.add(_Loop(path, i + 1, step, guarded));
    }
  }
  // Number the loops that share a step inside one file.
  final Map<String, int> seen = <String, int>{};
  for (final _Loop l in out) {
    final String k = '${l.path}\t${l.step}';
    seen[k] = (seen[k] ?? 0) + 1;
    l.nth = seen[k]!;
  }
  return out;
}

void main() {
  final List<_Loop> loops = _loopsInTree();

  test('no drawing loop steps by a number it did not check', () {
    final List<String> drawing = <String>[
      'lib/painters/',
      'lib/dxf/',
      'lib/engine/design/stair/',
      'lib/plan_editor/',
      'lib/plate_kernel/',
      'lib/report/',
    ];
    final List<String> bad = <String>[
      for (final _Loop l in loops)
        if (!l.guarded &&
            drawing.any((String d) => l.path.startsWith(d)) &&
            !_logged().contains(l.key))
          '${l.path}:${l.line}  step: ${l.step}',
    ];
    expect(
      bad,
      isEmpty,
      reason: 'a drawing loop stepped by a number nobody checked it advances '
          'by. Walk it with walkStepsOrNone from '
          'lib/engine/input/tools/drawing_steps.dart, or log it in '
          'test/painters/drawing_loops.txt with the reason it is still open:'
          '\n${bad.join('\n')}',
    );
  });

  test('the log and the tree are the same set of loops', () {
    final Set<String> inTree = <String>{
      for (final _Loop l in loops)
        if (!l.guarded) l.key,
    };
    final Set<String> logged = _logged();
    final List<String> missing = inTree.difference(logged).toList()..sort();
    final List<String> stale = logged.difference(inTree).toList()..sort();
    expect(
      missing,
      isEmpty,
      reason: 'these loops step by a number and are neither on the guard nor in '
          'the log:\n${missing.join('\n')}',
    );
    expect(
      stale,
      isEmpty,
      reason: 'these entries are in the log and no longer in the tree - a loop '
          'that was guarded or deleted leaves a line behind that reads as an '
          'open one:\n${stale.join('\n')}',
    );
  });
}

/// The log, as keys.
Set<String> _logged() => <String>{
      for (final String line in File('test/painters/drawing_loops.txt').readAsLinesSync())
        if (line.trim().isNotEmpty && !line.trimLeft().startsWith('#'))
          line.split('\t').take(3).join('\t'),
    };
