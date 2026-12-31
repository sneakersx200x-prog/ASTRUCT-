// Every sentence row in the bar schedule fills the slots its arguments provide.
//
// A row is one sentence with numbers in it: `trf('... {0} ... {1} ...', [a, b])`.
// When the slots and the arguments drift apart the row still prints a sentence,
// and the sentence still reads: it just names the wrong number. The column
// splice row did - `is {1} mm, so the splice is {2} mm` against
// `[phi, fcu, fy, L_d, splice, two laps]` printed "L_d at f16, fcu 30 and fy 400
// is 30 mm, so the splice is 30 mm and the two laps are 30 mm".
//
// A reader cannot catch that on the sheet: the sentence is grammatical and the
// numbers are plausible. So it is caught here, on the source, where the slot and
// the argument are both visible.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The calls that take a sentence with slots and a list of arguments.
const List<String> _fillers = <String>['trf', 'enf', 'arf', 'arFill', '_fill'];

/// One call's sentence and its argument list, split at the top level only: a
/// comma inside a nested call or a string is not a separator.
({String sentence, List<String> args})? _readCall(String src, int openParen) {
  var depth = 1;
  var j = openParen + 1;
  while (j < src.length && depth > 0) {
    if (src[j] == '(') depth++;
    if (src[j] == ')') depth--;
    j++;
  }
  final String body = src.substring(openParen + 1, j - 1);
  final List<String> parts = _splitTop(body);
  if (parts.length < 2) return null;
  final String head = parts[0].trim();
  final String sentence = head.contains("'")
      ? _literals(head)
      : (_constants[head] ?? '');
  if (!sentence.contains('{')) return null;
  String argText = parts[1].trim();
  argText = argText.replaceFirst(RegExp(r'^<[^>]*>\s*'), '');
  final String inner =
      argText.startsWith('[') ? argText.substring(1, argText.length - 1) : argText;
  return (sentence: sentence, args: _splitTop(inner));
}

/// The sentence a run of Dart string literals spells.
String _literals(String run) => RegExp(r"'((?:[^'\\]|\\.)*)'")
    .allMatches(run)
    .map((RegExpMatch m) => m.group(1)!)
    .join()
    .replaceAll(r"\'", "'");

/// The file's `const String name = '...';` sentences, by name.
///
/// A sentence held in a constant is the one a scan of the call sites cannot see:
/// the splice row was moved into `kColumnSpliceRule` so a test could fill its
/// slots, and a guard that only read the call would have gone quiet on the very
/// row it was written for.
final Map<String, String> _constants = <String, String>{};

void _readConstants(String src) {
  for (final RegExpMatch m in RegExp(
    r"const String (\w+) =\s*((?:'(?:[^'\\]|\\.)*'\s*)+);",
  ).allMatches(src)) {
    _constants[m.group(1)!] = _literals(m.group(2)!);
  }
}

List<String> _splitTop(String body) {
  final List<String> parts = <String>[];
  final StringBuffer buf = StringBuffer();
  var depth = 0;
  String? quote;
  for (var k = 0; k < body.length; k++) {
    final String c = body[k];
    if (quote != null) {
      buf.write(c);
      if (c == quote && body[k - 1] != r'\') quote = null;
      continue;
    }
    if (c == "'" || c == '"') {
      quote = c;
      buf.write(c);
    } else if (c == '(' || c == '[' || c == '{') {
      depth++;
      buf.write(c);
    } else if (c == ')' || c == ']' || c == '}') {
      depth--;
      buf.write(c);
    } else if (c == ',' && depth == 0) {
      parts.add(buf.toString());
      buf.clear();
    } else {
      buf.write(c);
    }
  }
  if (buf.toString().trim().isNotEmpty) parts.add(buf.toString());
  return parts;
}

void main() {
  test('every sentence in the bar schedule fills the slots it has arguments for',
      () {
    final String src =
        File('lib/engine/design/schedule/bar_schedules.dart').readAsStringSync();
    _constants.clear();
    _readConstants(src);
    final List<String> problems = <String>[];
    var sentences = 0;
    for (final String fn in _fillers) {
      for (final RegExpMatch m
          in RegExp('\\b$fn\\(').allMatches(src)) {
        final ({String sentence, List<String> args})? call =
            _readCall(src, m.end - 1);
        if (call == null) continue;
        sentences++;
        final List<int> slots = RegExp(r'\{(\d+)\}')
            .allMatches(call.sentence)
            .map((RegExpMatch s) => int.parse(s.group(1)!))
            .toSet()
            .toList()
          ..sort();
        final List<int> wanted =
            List<int>.generate(call.args.length, (int i) => i);
        if (slots.join(',') != wanted.join(',')) {
          final int line = src.substring(0, m.start).split('\n').length;
          problems.add('line $line: slots {${slots.join(',')}} with '
              '${call.args.length} arguments - "${call.sentence}"');
        }
      }
    }
    expect(sentences, greaterThan(30),
        reason: 'the scan found the schedule\'s sentences');
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
