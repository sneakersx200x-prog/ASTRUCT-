// The slab minimum steel is one function, and this is the guard on that.
//
// It was six copies before today: the solid slab's four-term MAX, the sheet's
// rho_s, the flat slab's MAX, the rib's, the topping's, and the stair's
// percentage. Each had its own numbers and three of them disagreed with the
// page on the mild grades - 0.15 % where the clause prints 0.25 %, which is 40 %
// less steel on a grade the clause sorts as mild.
//
// A text guard is only worth having if it is exact. This one reads the source,
// drops the string literals (a sentence that describes the workbook's formula is
// not a computation), and then fails on the clause's numbers appearing in code
// anywhere outside the one function that owns them.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The numbers of cl. 6-2-1-2-3 in code: the two floors as fractions, and the
/// 0.6 A_c / f_y ratio as a multiplication.
final RegExp _clauseNumbers = RegExp(r'0\.0015|0\.0018|0\.0025|0\.6\s*\*');

/// The folders that must take the clause from the one function.
const List<String> _guarded = <String>[
  'lib/engine/design/slab',
  'lib/engine/design/stair',
];

/// One line with its single-quoted string literals removed, so a sentence about
/// the sheet is not read as code. Escaped quotes are handled; a multi-line
/// string is not, and no such string holds these numbers.
String _withoutStrings(String line) {
  final StringBuffer out = StringBuffer();
  var inString = false;
  for (int i = 0; i < line.length; i++) {
    final String ch = line[i];
    if (ch == r'\') {
      i++;
      continue;
    }
    if (ch == "'") {
      inString = !inString;
      continue;
    }
    if (!inString) out.write(ch);
  }
  return out.toString();
}

void main() {
  test('the clause numbers are written in one place only', () {
    final List<String> found = <String>[];
    for (final String root in _guarded) {
      for (final FileSystemEntity e in Directory(root).listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        final List<String> lines = e.readAsLinesSync();
        for (int i = 0; i < lines.length; i++) {
          final String line = lines[i];
          if (line.trimLeft().startsWith('//')) continue;
          final String code = _withoutStrings(line);
          if (_clauseNumbers.hasMatch(code)) {
            found.add('${e.path}:${i + 1}: ${line.trim()}');
          }
        }
      }
    }
    expect(
      found,
      isEmpty,
      reason:
          'the minimum steel of 6-2-1-2-3 lives in '
          'minimumSlabSteelPerMeterMm2 (lib/engine/input/tools/k_limits.dart). '
          'A second copy is a second answer to the clause, and the copy that '
          'drifts is the one nobody reads.\n${found.join('\n')}',
    );
  });

  test('the one function is where they live', () {
    // The guard above is only meaningful if the numbers are still somewhere:
    // a scan that passes because the clause was deleted is not a pass.
    final String source = File(
      'lib/engine/input/tools/k_limits.dart',
    ).readAsStringSync();
    expect(source, contains('0.0025'));
    expect(source, contains('0.0015'));
    expect(source, contains('0.6 * ac / fy'));
  });
}
