// A note's Arabic is a translation, not the English key handed back.
//
// `Check.note()` picks its language when the row is read, so the timing is
// right. The failure is one step earlier: `noteAr: tr('…')` where the string
// has no entry in the dictionary - `tr` returns the key unchanged, and the
// engineer reads an English sentence on an Arabic page. The crack card shipped
// three of those, and no test saw it because the English side was correct.
//
// The scan reads the shape rather than running the app: every `noteAr: tr(...)`
// in lib, with the argument resolved through the file's own string constants,
// must have an entry in the dictionary.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/l10n/l10n.dart' show translations;

/// String constants in one file, `name -> value`, so `tr(kSomeNote)` can be
/// followed to the sentence it carries.
Map<String, String> constantsIn(String source) {
  final Map<String, String> out = <String, String>{};
  final RegExp decl = RegExp(r'const\s+String\s+(\w+)\s*=');
  final RegExp literal = RegExp(r"'((?:[^'\\]|\\.)*)'");
  for (final RegExpMatch m in decl.allMatches(source)) {
    // A long sentence is written as adjacent literals, and Dart joins them:
    // reading only the first one gives a key that is a prefix of the real one
    // and a false red. Everything up to the semicolon is one value.
    final int start = m.end;
    // The terminating semicolon, not the first one: a sentence can hold one of
    // its own - `no width was computed; {0}` - and stopping there truncates the
    // key and reports a red that is not there.
    var end = -1;
    var inQuote = false;
    for (var i = start; i < source.length; i++) {
      final String ch = source[i];
      if (ch == "'" && (i == 0 || source[i - 1] != r'\')) inQuote = !inQuote;
      if (ch == ';' && !inQuote) {
        end = i;
        break;
      }
    }
    if (end < 0) continue;
    final String body = source.substring(start, end);
    final StringBuffer value = StringBuffer();
    for (final RegExpMatch l in literal.allMatches(body)) {
      value.write(l.group(1));
    }
    if (value.isNotEmpty) out[m.group(1)!] = value.toString();
  }
  return out;
}

void main() {
  test('every note that is translated has an entry behind it', () {
    final List<String> missing = <String>[];
    var seen = 0;
    final RegExp call = RegExp(r"noteAr:\s*tr\(\s*(?:'([^']*)'|(\w+))\s*\)");
    for (final FileSystemEntity e
        in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String source = e.readAsStringSync();
      final Map<String, String> consts = constantsIn(source);
      final List<String> lines = source.split('\n');
      for (var i = 0; i < lines.length; i++) {
        for (final RegExpMatch m in call.allMatches(lines[i])) {
          final String? key = m.group(1) ?? consts[m.group(2)!];
          if (key == null) continue;
          seen++;
          // An entry whose value is its own key is not a translation: that is
          // the same English sentence the reader already could not read.
          final String? ar = translations[key];
          if (ar == null || ar == key) {
            missing.add('${e.path}:${i + 1} $key');
          }
        }
      }
    }
    // The count is printed, not gated. It used to demand more than ten sites,
    // and when the notes moved to keys the count fell to nine and the test went
    // red on a clean head - a red that is always red teaches everyone to read
    // past the list, and the next real red hides in it. What this scan is for is
    // the assertion below: a `noteAr: tr(...)` whose key has no entry prints
    // English on an Arabic page. Zero sites is a clean answer to that, not a
    // failure.
    expect(
      missing,
      isEmpty,
      reason: 'a note prints English on an Arabic page:\n${missing.join('\n')}',
    );
    // ignore: avoid_print
    print('note arabic: $seen translated notes, ${missing.length} without an entry');
  });
}
