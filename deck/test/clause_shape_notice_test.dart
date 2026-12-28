// The printed shape of a clause number, reported and never failed on.
//
// The print's Arabic-Indic digits render right to left: ٦-٤-٧ is the clause
// 6-4-7, and an extraction that reads the digits left to right prints 7-4-6.
// Both shapes look like clause numbers, and a rule that fails on either one
// would fail on the correct citations too - so this gate reports them for
// review instead of judging them. Silence is what it must not do: the reversed
// shape sat in a comment in a structural file for as long as the guard only
// looked at prose references.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The pairs that are each other's printed shape, and the ones seen tonight.
const List<String> kWatch = <String>[
  '6-4-7',
  '7-4-6',
  '6-2-5-5-6',
  '6-8-1-3-1',
];

void main() {
  test('every clause number that could be a printed shape is listed', () {
    final List<String> hits = <String>[];
    for (final FileSystemEntity e
        in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> lines = e.readAsStringSync().split('\n');
      for (var i = 0; i < lines.length; i++) {
        for (final String w in kWatch) {
          if (lines[i].contains(w)) {
            hits.add('${e.path}:${i + 1}  $w  ${lines[i].trim()}');
          }
        }
      }
    }
    // A report, not a verdict: the line below is what the gate says. A citation
    // of 6-4-7 on p.6-55 is right, a 7-4-6 on the same page is the digits read
    // the wrong way, and only a reader can tell them apart.
    // ignore: avoid_print
    print('PRINTED-SHAPE CANDIDATES: ${hits.length}');
    for (final String h in hits) {
      // ignore: avoid_print
      print('  $h');
    }
    expect(hits, isNotEmpty, reason: 'the scan itself must find the file');
  });
}
