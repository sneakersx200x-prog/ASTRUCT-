// A check must not pass on a value the project never gave.
//
// The stair module carried `const supportWidth = 350.0` inside a check: a
// number no table asked for and no model gave, standing where the project's own
// beam width belongs. At bearing 200 it made the available anchorage 550 mm
// instead of the 450 a 250 mm beam gives, and printed PASS on a row that fails.
// The same shape sat in the saw-tooth check, where `(toothRiser ?? 0) + 1e-6 >=
// (toothNose ?? 0)` read 0 >= 0 and passed with no tooth entered at all.
//
// So the rule this file holds, mechanically: the expression that decides a
// check may not fall back to a number. A missing value is a refusal by name -
// the check says which number is missing - not a zero, not a default, and not
// something this module chose.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Files whose checks this rule covers.
const _files = [
  'lib/engine/design/stair/stair_detailing.dart',
  'lib/engine/design/stair/stair_engine.dart',
];

void main() {
  test('no check decides on a default number', () {
    final offenders = <String>[];
    for (final path in _files) {
      final file = File(path);
      expect(file.existsSync(), isTrue, reason: 'run from the package root');
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].contains('passes:')) continue;
        // The condition may run over several lines; read to the closing bracket
        // of the argument, which is the line that ends the expression.
        final window = lines.sublist(i, (i + 6).clamp(0, lines.length)).join('\n');
        final condition = window.split('passes:').skip(1).first;
        // A fallback to a literal: `?? 0`, `?? 350.0`, `?? 25`.
        if (RegExp(r'\?\?\s*-?[0-9]').hasMatch(condition)) {
          offenders.add('$path:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'a check that decides on a default number passes on an input the '
          'project never gave:\n${offenders.join('\n')}',
    );
  });

  test('the guard reads the file it claims to', () {
    // A guard that scans nothing passes everything: this one proves it can see
    // a `passes:` line at all, and that the pattern it hunts is real.
    final lines = File(_files.first).readAsLinesSync();
    expect(
      lines.where((l) => l.contains('passes:')).length,
      greaterThan(5),
      reason: 'the stair detailer builds its checks here',
    );
    expect(RegExp(r'\?\?\s*-?[0-9]').hasMatch('passes: (a ?? 0) > 1'), isTrue);
    expect(
      RegExp(r'\?\?\s*-?[0-9]').hasMatch('passes: a != null && a > 1'),
      isFalse,
    );
  });
}
