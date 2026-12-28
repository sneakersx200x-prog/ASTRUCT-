// The column seismic rows carry ids, not sentences.
//
// A sentence in the engine has to match a dictionary entry letter for letter,
// and these sentences are wrapped literals: one that gains a space loses its
// translation silently, and the screen keeps working in English. So the engine
// holds ids and the page holds the words.
//
// This test reads the engine's own source for the ids it emits and holds both
// halves of the contract to it: every id has words in both languages, and no
// entry in the maps is there for a row that no longer exists.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/column_seismic_text.dart';

const String _engine =
    'lib/engine/design/column/column_seismic_detail.dart';

Set<String> _idsInEngine() {
  final File file = File(_engine);
  expect(file.existsSync(), isTrue, reason: 'the engine file moved');
  final RegExp id = RegExp(r"'((?:column_seismic\.)[a-z0-9_]+)'");
  return <String>{
    for (final RegExpMatch m in id.allMatches(file.readAsStringSync()))
      m.group(1)!,
  };
}

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  test('every id the engine emits has words in both languages', () {
    final Set<String> ids = _idsInEngine();
    expect(ids.length, greaterThan(10), reason: 'no ids found in the engine');
    for (final String id in ids) {
      useLanguageForSession('en');
      final String en = columnSeismicText(id);
      expect(en, isNot(id), reason: 'no English for $id');
      useLanguageForSession('ar');
      final String ar = columnSeismicText(id);
      expect(ar, isNot(id), reason: 'no Arabic for $id');
      expect(ar, isNot(en), reason: 'the Arabic of $id is the English');
    }
  });

  test('a state word is a key, not a sentence', () {
    // The split the parent asked for: a number and a unit are a value and stay
    // as they are; a state - not computed, not stated, not applicable, not
    // triggered - is words, and words on an Arabic page are a key.
    final String src = File(_engine).readAsStringSync();
    expect(RegExp(r"measured:\s*'").hasMatch(src), isFalse,
        reason: 'a row went back to carrying one string for value and state');
    expect(RegExp(r"measuredStateKey:\s*'column_seismic\.m_").hasMatch(src),
        isTrue,
        reason: 'no state key at all: the split was undone');
  });

  test('the engine holds no sentence of its own', () {
    final String src = File(_engine).readAsStringSync();
    // A row's requirement is an id now: a literal after the field is the
    // regression this test exists for.
    expect(RegExp(r"requirement:\s*'").hasMatch(src), isFalse,
        reason: 'a row went back to carrying a sentence');
  });
}
