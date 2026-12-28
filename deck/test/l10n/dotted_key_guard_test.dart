import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every dotted key carries both of its sides.
///
/// A sentence key is its own English: `tr('Design load')` can answer with the
/// key and be right. A dotted key is an address, not words - `beams.no_panel`
/// says nothing to a reader - so an English page needs a second map, and a key
/// that is in one map and not the other prints the address itself where a
/// sentence belongs.
///
/// Three failures are caught here:
///   * a dotted key in the Arabic map with no English text
///   * an English text with no Arabic key
///   * a dotted key written in the app that is in neither map
void main() {
  final RegExp dotted = RegExp(r'^[a-z][a-z0-9_]*(\.[a-z0-9_]+)+$');
  final RegExp entry = RegExp(r"^\s{2}'((?:\\.|[^'\\])*)':");
  final RegExp callSite =
      RegExp(r"\b(?:tr|trf|trKey)\(\s*'([a-z][a-z0-9_]*(?:\.[a-z0-9_]+)+)'");
  final RegExp returnedKey = RegExp(r"return '([a-z][a-z0-9_]*(?:\.[a-z0-9_]+)+)';");

  final String source = File('lib/l10n/l10n.dart').readAsStringSync();

  Set<String> keysOf(String name) {
    final int start = source.indexOf('const Map<String, String> $name = {');
    expect(start, isNot(-1), reason: '$name is not in l10n.dart');
    final int end = source.indexOf('\n};', start);
    expect(end, isNot(-1), reason: '$name is not closed');
    final String body = source.substring(start, end);
    return {
      for (final Match m in entry.allMatches(body))
        m.group(1)!.replaceAll(r"\'", "'"),
    }.where(dotted.hasMatch).toSet();
  }

  final Set<String> arabic = keysOf('_ar');
  final Set<String> english = keysOf('_en');

  test('every dotted key has an English text', () {
    expect(arabic.difference(english), isEmpty,
        reason: 'a dotted key with no English text prints as the key itself on '
            'an English page');
  });

  test('every English text has a dotted key', () {
    expect(english.difference(arabic), isEmpty,
        reason: 'an English text with no Arabic key is a key that is half there');
  });

  test('no dotted key is written in the app and missing from both maps', () {
    final Set<String> missing = <String>{};
    for (final FileSystemEntity e
        in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String text = e.readAsStringSync();
      for (final RegExp re in <RegExp>[callSite, returnedKey]) {
        for (final Match m in re.allMatches(text)) {
          final String key = m.group(1)!;
          if (!dotted.hasMatch(key)) continue;
          if (key.endsWith('.dart')) continue;
          if (!arabic.contains(key) && !english.contains(key)) {
            missing.add('$key (${e.path})');
          }
        }
      }
    }
    expect(missing, isEmpty,
        reason: 'a dotted key used in the app is in neither map, so both '
            'languages print the address:\n${missing.join('\n')}');
  });
}
