// Every sentence a check prints has to exist in the dictionary, in both
// languages.
//
// The dictionary guard (`number_isolate_guard_test.dart`) checks the entries
// that are there: it cannot see a `noteKey` the code passes and the map has
// never heard of. A row added without its Arabic then passes every guard and
// prints English on the Arabic page - which is what happened to the clear
// spacing row. A guard that only reads the map is a guard on half the problem.
//
// This test reads the code: every `noteKey:`, `nameKey:` and `refusalKey:`
// literal, plus the `const String k...` constants those fields point at, and
// every key of the map in `lib/l10n/l10n.dart`. The two sets have to be the
// same set. It is written to start red - a test that is green the first time it
// runs has not measured anything.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The fields whose value is a dictionary key.
const List<String> _keyFields = <String>['noteKey', 'nameKey', 'refusalKey'];

/// Reads one string literal, single or double quoted, at [i]; null if there is
/// none there.
(String, int)? _literal(String src, int i) {
  while (i < src.length && (src[i] == ' ' || src[i] == '\n' || src[i] == '\r')) {
    i++;
  }
  if (i >= src.length) return null;
  final String quote = src[i];
  if (quote != "'" && quote != '"') return null;
  final StringBuffer out = StringBuffer();
  i++;
  while (i < src.length) {
    final String c = src[i];
    if (c == r'\') {
      // An escape is one character of the key, not two: the map writes
      // `column\'s` and the engine writes `column's`, and a parser that keeps
      // the backslash reports a translated sentence as missing.
      final String next = i + 1 < src.length ? src[i + 1] : '';
      if (next == "'" || next == '"' || next == r'\') {
        out.write(next);
      } else {
        out.write(c);
        out.write(next);
      }
      i += 2;
      continue;
    }
    if (c == quote) {
      return (out.toString(), i + 1);
    }
    out.write(c);
    i++;
  }
  return null;
}

/// The literal that starts at [i], joining the adjacent literals a wrapped
/// sentence is written as.
String? _joined(String src, int i) {
  final StringBuffer out = StringBuffer();
  bool any = false;
  int at = i;
  while (true) {
    final (String, int)? lit = _literal(src, at);
    if (lit == null) break;
    out.write(lit.$1);
    at = lit.$2;
    any = true;
  }
  return any ? out.toString() : null;
}

/// The identifiers a key field points at, e.g. `noteKey: kSomething`.
Set<String> _identifierKeys(String src) {
  final Set<String> out = <String>{};
  for (final String field in _keyFields) {
    for (final RegExpMatch m
        in RegExp('$field:\\s*([A-Za-z_][A-Za-z0-9_]*)').allMatches(src)) {
      out.add(m.group(1)!);
    }
  }
  return out;
}

/// The value of `const String <name> = '...'`, joined across its literals.
String? _constantValue(List<String> sources, String name) {
  final RegExp decl = RegExp('const String\\s+$name\\s*=\\s*');
  for (final String src in sources) {
    final RegExpMatch? m = decl.firstMatch(src);
    if (m == null) continue;
    return _joined(src, m.end);
  }
  return null;
}

List<String> _dartFiles(String dir) => Directory(dir)
    .listSync(recursive: true)
    .whereType<File>()
    .map((File f) => f.path)
    .where((String p) => p.endsWith('.dart'))
    .toList();

void main() {
  final List<String> libFiles = _dartFiles('lib')
      .where((String p) => !p.endsWith('l10n/l10n.dart'))
      .toList();
  final List<String> sources =
      libFiles.map((String p) => File(p).readAsStringSync()).toList();
  final String l10n = File('lib/l10n/l10n.dart').readAsStringSync();

  /// The keys the map holds, in the map's own order.
  final Set<String> mapKeys = <String>{};
  // A key can be written in either quote style: the map uses double quotes for
  // a sentence with an apostrophe in it, and a parser that only looked for
  // single quotes reported two translated sentences as missing.
  for (final RegExpMatch m
      in RegExp('^\\s{2}[\'"]', multiLine: true).allMatches(l10n)) {
    final int quoteAt = m.start + m.group(0)!.length - 1;
    final String? key = _joined(l10n, quoteAt);
    if (key == null) continue;
    mapKeys.add(key);
  }

  /// Every key the code passes to a row.
  final Set<String> codeKeys = <String>{};
  final Set<String> unresolved = <String>{};
  for (int i = 0; i < libFiles.length; i++) {
    final String src = sources[i];
    for (final String field in _keyFields) {
      for (final RegExpMatch m
          in RegExp('$field:\\s*').allMatches(src)) {
        final int at = m.end;
        final String? lit = _joined(src, at);
        if (lit != null) {
          codeKeys.add(lit);
        }
      }
    }
    for (final String id in _identifierKeys(src)) {
      // Only the dictionary constants are followed. A field can also be handed
      // a variable - `noteKey: row.noteKey` - and that value is not a literal
      // this test can read; it is the same sentence by another route, and the
      // literal it came from was checked where it was written.
      if (!RegExp(r'^k[A-Z]').hasMatch(id)) continue;
      final String? value = _constantValue(sources, id);
      if (value == null) {
        unresolved.add(id);
      } else {
        codeKeys.add(value);
      }
    }
  }

  test('the map is read at all', () {
    expect(mapKeys.length, greaterThan(200),
        reason: 'the dictionary was parsed');
    expect(codeKeys.length, greaterThan(20), reason: 'the code was parsed');
  });

  test('every key the code passes is in the dictionary', () {
    final List<String> missing =
        codeKeys.where((String k) => !mapKeys.contains(k)).toList()..sort();
    expect(
      missing,
      isEmpty,
      reason: '${missing.length} sentence(s) the engine prints have no entry '
          'in lib/l10n/l10n.dart, so they print English on the Arabic page:\n'
          '${missing.take(40).map((String k) => '  · ${k.length > 90 ? '${k.substring(0, 90)}...' : k}').join('\n')}',
    );
  });

  test('every constant a key field points at was found', () {
    expect(unresolved, isEmpty,
        reason: 'a key field points at a constant this test could not read: '
            '$unresolved');
  });
}
