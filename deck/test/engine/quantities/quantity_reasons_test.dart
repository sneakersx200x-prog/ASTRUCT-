// One state, one sentence.
//
// The bill and the quantities card wrote the same fact two ways, so the user
// read two facts. The fix is a vocabulary: a part with no number names its
// state with an id, and the sentence is the dictionary's entry for that id.
// This test is the guard on that. It fails when
//
//   - a part names an id the vocabulary does not hold (a reader would print
//     nothing, or invent words), or
//   - a fixed sentence in the dictionary is not the sentence the engine
//     actually produces for that state (two readers, two sentences again).
//
// It reads the engine's own sources on purpose: the point is that the words at
// the site and the words in the dictionary are one string, and a model built in
// a test would only re-prove that this test can build a model.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/quantities/quantity_reasons.dart';

const String _dir = 'lib/engine/design/quantities';

/// The source with quotes, line breaks and repeated spaces removed, so a
/// sentence split over two Dart string literals still reads as one sentence.
String _flat(String s) => s
    .replaceAll("'", '')
    .replaceAll('\\', '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

void main() {
  final Map<String, String> raw = <String, String>{};
  for (final FileSystemEntity e
      in Directory(_dir).listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.dart')) continue;
    // The dictionary is not a reader: its own words must not satisfy the
    // drift check, or the check would always pass.
    if (e.path.endsWith('quantity_reasons.dart')) continue;
    raw[e.path] = e.readAsStringSync();
  }
  final Map<String, String> sources = <String, String>{
    for (final MapEntry<String, String> e in raw.entries) e.key: _flat(e.value)
  };
  final String all = sources.values.join(' ');

  test('every reason id the engine names is in the vocabulary', () {
    final Set<String> named = <String>{};
    for (final String src in raw.values) {
      // Every id quoted after a `missingId:` up to the end of that argument,
      // so the plain and the conditional forms are both read.
      for (final RegExpMatch block
          in RegExp(r'missingId:([\s\S]{0,400}?)\n\s*[,)]').allMatches(src)) {
        for (final RegExpMatch m
            in RegExp(r"'([a-z][a-z_]*\.[a-z][a-z_]*)'").allMatches(block.group(1)!)) {
          named.add(m.group(1)!);
        }
      }
    }
    expect(named, isNotEmpty, reason: 'no part names a reason id');
    final List<String> unknown =
        named.where((String id) => quantityReasonById(id) == null).toList();
    expect(unknown, isEmpty,
        reason: 'the engine names ids the vocabulary does not hold: $unknown');
  });

  test('no id is declared twice', () {
    final List<String> ids =
        kQuantityReasons.map((QuantityReason r) => r.id).toList();
    expect(ids.toSet().length, ids.length, reason: 'a duplicated id: $ids');
  });

  test('every id is dotted lower case', () {
    for (final QuantityReason r in kQuantityReasons) {
      expect(RegExp(r'^[a-z][a-z_]*\.[a-z][a-z_]*$').hasMatch(r.id), isTrue,
          reason: 'bad id shape: ${r.id}');
    }
  });

  test('a fixed sentence is the sentence the engine produces', () {
    final List<String> drifted = <String>[];
    for (final QuantityReason r in kQuantityReasons) {
      final String? text = r.text;
      if (text == null) continue; // dynamic: the engine supplies the words
      if (!all.contains(_flat(text))) drifted.add(r.id);
    }
    expect(drifted, isEmpty,
        reason: 'the dictionary and the engine write this state differently: '
            '$drifted');
  });
}
