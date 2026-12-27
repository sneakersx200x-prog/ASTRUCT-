// A key is the program's word for a field; the reader gets his own.
//
// The columns screen printed 'f_cu' and 'f_y' to the engineer because the
// dictionary mapped those keys to themselves. A storage key is not a name: it is
// what the file holds, and nobody who designs concrete reads it.
//
// Two checks. Every key a screen hands to tr() must come back with Arabic in it,
// unless the key is a symbol (no underscore) - a formula may print 'b_j', a
// label may not. And every name the project reports as missing must come back
// named.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/l10n.dart';
import 'package:astruct/engine/input/text/language.dart';

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  test('every key a screen hands to tr() is a name, not a storage key', () {
    final RegExp call = RegExp(r"tr\(\s*'((?:[^'\\]|\\.)*)'");
    final List<String> raw = <String>[];
    for (final FileSystemEntity e in Directory('lib/screens').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String src = e.readAsStringSync();
      for (final RegExpMatch m in call.allMatches(src)) {
        final String key = m.group(1)!;
        if (!key.contains('_')) continue; // a symbol, not a label
        final String shown = tr(key);
        if (_arabic.hasMatch(shown)) continue;
        raw.add('${e.path}: $key -> $shown');
      }
    }
    expect(raw, isEmpty, reason: 'these show a storage key to the reader');
  });

  test('what the project calls missing is named in Arabic', () {
    const ProjectInputs none = ProjectInputs.empty();
    for (final String k in materialsReadiness(none).unset) {
      expect(_arabic.hasMatch(tr(k)), isTrue, reason: '$k is shown raw');
    }
    final MaterialsReadiness entered = materialsReadiness(
      ProjectInputs(project: Project(name: 'p')),
    );
    for (final String k in entered.unset) {
      expect(_arabic.hasMatch(tr(k)), isTrue, reason: '$k is shown raw');
    }
  });
}
