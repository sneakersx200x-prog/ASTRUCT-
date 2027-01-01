// A storage key is an address, and a sentence is not.
//
// `slab.tensionZoneEnd` reached the verification tab inside the sentence the
// engineer reads: «ليه تحت المراجعة: ... والناقص هو فين بتنتهي منطقة الشد —
// slab.tensionZoneEnd، المسافة من وش الركيزة». The key is the code's name for
// the project input, and the engineer has no way to read it: it is not a word
// in his language and not a symbol on the sheet.
//
// The engine row that printed it was fixed in `e92ce8eec`, and the test beside
// it (`test/engine/checks_speak_no_storage_keys_test.dart`) holds that one row.
// This is the other half: the pages and the report.
//
// The rule is the shape of the token and not a list of names. A name list ages
// - the next field is a name nobody wrote down - and a shape does not: a
// storage key is a lowercase word, a dot, and another word, and a sentence a
// person reads does not carry one.
//
// Two shapes are allowed, and both are addresses rather than words:
//   * a literal that IS the key, `tr('beams.no_panel')`, which the dictionary
//     resolves - `key_guard_test` holds every such literal to the table, and
//     `dotted_key_guard_test` holds the two sides of the table together;
//   * a page reference or a unit that happens to carry a dot, `p.4-66`,
//     `kN.m/m`, `beam_report.dart`, which is what the code prints and the
//     sheet prints.
// A key inside a longer literal is the defect, whatever it is handed to: a
// `Text`, a `tpl`, a `tr`, or a document row.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A lowercase word, a dot, and another word: `slab.tensionZoneEnd`.
final RegExp _dotted =
    RegExp(r'(?<![A-Za-z0-9_])[a-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+');

/// The tails that make a dotted token a file name rather than an address.
const Set<String> _fileTails = <String>{
  'dart', 'yaml', 'json', 'png', 'pdf', 'ttf', 'otf', 'svg', 'csv', 'md', 'txt',
  'jpg', 'jpeg', 'webp', 'lock', 'gradle', 'kt', 'swift', 'sh', 'py',
};

/// The dotted tokens that are notation, not names.
const Set<String> _notation = <String>{'kN.m', 'kN.m/m', 'N.mm', 'kNm.m'};

/// Whether a dotted token is a storage key.
///
/// A page reference (`p.4-66`) never reaches here: the tail has to start with a
/// letter. A file name does, and so does a unit, and neither is an address.
bool isStorageKey(String token) {
  final List<String> parts = token.split('.');
  if (parts.length < 2) return false;
  if (parts.first.length < 2 || parts.last.length < 2) return false;
  if (_fileTails.contains(parts.last)) return false;
  if (_notation.contains(token)) return false;
  return true;
}

/// Every string literal in [source], as Dart reads it.
///
/// Comments are skipped, an escaped quote does not end a literal, and an
/// interpolation is a hole: the number in it is filled at the call site and is
/// not part of the sentence the reader sees. Two literals with only whitespace
/// between them are one sentence to Dart, so they are one here: a key split
/// across a line break is the same defect as a key on one line.
List<String> literalsIn(String source) {
  final List<String> out = <String>[];
  var i = 0;
  while (i < source.length) {
    final String c = source[i];
    if (c == '/' && i + 1 < source.length && source[i + 1] == '/') {
      while (i < source.length && source[i] != '\n') {
        i++;
      }
      continue;
    }
    if (c == '/' && i + 1 < source.length && source[i + 1] == '*') {
      i += 2;
      while (i + 1 < source.length &&
          !(source[i] == '*' && source[i + 1] == '/')) {
        i++;
      }
      i += 2;
      continue;
    }
    if (!_startsLiteral(source, i)) {
      i++;
      continue;
    }
    final StringBuffer buf = StringBuffer();
    while (i < source.length && _startsLiteral(source, i)) {
      if (source[i] == 'r') i++;
      final String quote = source[i];
      i++;
      while (i < source.length) {
        final String ch = source[i];
        if (ch == r'\') {
          i += 2;
          continue;
        }
        if (ch == quote) {
          i++;
          break;
        }
        if (ch == r'$' && i + 1 < source.length && source[i + 1] == '{') {
          var depth = 0;
          while (i < source.length) {
            if (source[i] == '{') depth++;
            if (source[i] == '}') {
              depth--;
              if (depth == 0) {
                i++;
                break;
              }
            }
            i++;
          }
          buf.write(' ');
          continue;
        }
        buf.write(ch);
        i++;
      }
      // Only whitespace between two literals: a comma or an operator ends the
      // sentence and the next literal is a different one.
      var j = i;
      while (j < source.length &&
          (source[j] == ' ' || source[j] == '\t' || source[j] == '\n')) {
        j++;
      }
      if (j < source.length && _startsLiteral(source, j)) {
        i = j;
        continue;
      }
      break;
    }
    out.add(buf.toString());
  }
  return out;
}

/// Whether a literal starts at [i].
bool _startsLiteral(String source, int i) {
  if (i >= source.length) return false;
  final String c = source[i];
  if (c == "'" || c == '"') return true;
  return c == 'r' &&
      i + 1 < source.length &&
      (source[i + 1] == "'" || source[i + 1] == '"');
}

/// The storage keys that sit inside a sentence in [source], as `path: key`.
///
/// A literal that is only the key is an address and passes; a literal that
/// carries the key among other words is the defect.
List<String> keysInSentences(String source, {String path = ''}) {
  final List<String> out = <String>[];
  for (final String literal in literalsIn(source)) {
    for (final Match m in _dotted.allMatches(literal)) {
      final String token = m.group(0)!;
      if (!isStorageKey(token)) continue;
      if (literal.trim() == token) continue;
      out.add('$path: $token in "$literal"');
    }
  }
  return out;
}

void main() {
  // The scanner itself, so a guard that stopped matching is a failure and not
  // a silent pass. The planted sentence is the one the verification tab printed.
  test('the guard bites on the sentence that printed the key', () {
    const String planted = '''
      Text('Why it is under review: the drawn length is on the schedule, and '
          'what is missing is where its tension zone ends - '
          '`slab.tensionZoneEnd`, the distance from the support face'),
    ''';
    expect(keysInSentences(planted), <String>[
      ': slab.tensionZoneEnd in "Why it is under review: the drawn length is on '
          'the schedule, and what is missing is where its tension zone ends - '
          '`slab.tensionZoneEnd`, the distance from the support face"',
    ]);
  });

  test('an address on its own is not a sentence', () {
    expect(keysInSentences("tr('beams.no_panel')"), isEmpty);
    expect(keysInSentences("Text(tr('slab.cover.bothLegs'))"), isEmpty);
  });

  test('a page reference, a unit and a file name are not storage keys', () {
    expect(keysInSentences("'cl 4-3-2 p.4-66 · 83.04 kNm · kN.m/m'"), isEmpty);
    expect(keysInSentences("'footing_plan_page.dart'"), isEmpty);
    // A row's provenance line names the code that computed it, and it is a
    // reference the reader is given on purpose: `footing_engine.dart:
    // FootingEquilibrium.axialKN` is where the number came from, not an address
    // in the project. The token starts with a capital, which is how the two
    // shapes are told apart.
    expect(keysInSentences("'footing_engine.dart: FootingEquilibrium.axialKN'"),
        isEmpty);
    expect(isStorageKey('slab.tensionZoneEnd'), isTrue);
    expect(isStorageKey('beams.no_panel'), isTrue);
    expect(isStorageKey('p.4-66'), isFalse);
    expect(isStorageKey('kN.m'), isFalse);
  });

  test('no page or report literal carries a storage key inside a sentence', () {
    final List<String> found = <String>[];
    var read = 0;
    for (final String dir in <String>['lib/screens', 'lib/report']) {
      for (final FileSystemEntity e
          in Directory(dir).listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        read++;
        found.addAll(
            keysInSentences(e.readAsStringSync(), path: e.path));
      }
    }
    expect(read, greaterThan(70),
        reason: 'a sweep that read $read files is not a sweep of the pages');
    expect(found, isEmpty,
        reason: 'a storage key is an address in the project, not a word the '
            'engineer reads:\n${found.join('\n')}');
  });
}
