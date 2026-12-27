import 'dart:io';

import 'package:astruct/engine/input/text/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every literal handed to tr() or trf() in the deck has an entry in the key
/// table.
///
/// A missing key falls back to English, which is visible in a render and
/// invisible in a diff, so this is the hook that makes the drift catchable. The
/// literals are stitched the way Dart stitches them - two adjacent string
/// literals are one key - because a scanner that reads only the first line
/// reports a dozen keys as missing that are present and correct.
/// The literal as Dart reads it: a guard that compares escaped source text
/// with a decoded dictionary key reports a key as missing that is present and
/// correct, which is how a guard teaches people to ignore it.
String _unescape(String s) {
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (s[i] != r'\' || i + 1 >= s.length) {
      out.write(s[i]);
      continue;
    }
    final String next = s[i + 1];
    switch (next) {
      case 'n':
        out.write('\n');
        i++;
        break;
      case 't':
        out.write('\t');
        i++;
        break;
      case 'u':
        final String hex = s.substring(i + 2, i + 6);
        out.write(String.fromCharCode(int.parse(hex, radix: 16)));
        i += 5;
        break;
      default:
        out.write(next);
        i++;
    }
  }
  return out.toString();
}

void main() {
  test('every display literal the deck hands to tr() is a key', () {
    final List<String> missing = <String>[];
    final RegExp call = RegExp(r'(?<![\w.])(?:tr|trf)\(\s*((?:\x27(?:[^\x27\\]|\\.)*\x27\s*)+)');
    final RegExp piece = RegExp(r"\x27((?:[^\x27\\]|\\.)*)\x27");
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('engine/input/text/l10n.dart')) continue;
      final String source = e.readAsStringSync();
      for (final RegExpMatch m in call.allMatches(source)) {
        final String key = _unescape(piece
            .allMatches(m.group(1)!)
            .map((RegExpMatch p) => p.group(1)!)
            .join());
        // A literal built with an interpolation is not a key: the number in it
        // is filled at the call site.
        if (key.contains(r'$')) continue;
        if (!translations.containsKey(key)) missing.add('${e.path}: $key');
      }
    }
    expect(missing, isEmpty, reason: 'literals with no Arabic entry:\n${missing.join('\n')}');
  });
}
