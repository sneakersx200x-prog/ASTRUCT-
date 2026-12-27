// The guards over the verification rows, as data.
//
// The rows live in `specs/verification-rows.json`, ported from the old app's
// engines. Four things about them are not a matter of taste, and each one was a
// real defect before it was a test:
//
//  * a badge that says PASS or FAIL over a sentence saying the row was not
//    compared sends an engineer to change a design nobody checked;
//  * a note carrying two languages in one paragraph is laid out interleaved and
//    reads as a sentence repeated and cut;
//  * a row the engine could not compute has to name the field that fills it, and
//    the line's first words have to be its own verdict - a review row wearing
//    "to compute it" sends the reader looking for a field that is not the
//    problem;
//  * every row names a source. A clause with no page says so; a blank cell does
//    not.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _verdicts = {
  'PASS',
  'FAIL',
  'REVIEW',
  'NOT COMPUTED',
  'CODE SILENT',
  'NOT CHECKED BY THE ENGINE',
  'NOT APPLICABLE',
};

/// The line's own opening words, per verdict. A row that could not be computed
/// says what to fill; one whose input no screen holds says that instead.
const _fillPrefixes = {
  'NOT COMPUTED': ['To compute it', 'No field'],
  'REVIEW': ['Why it is under review'],
  'FAIL': ['Why it failed'],
};

void main() {
  late List<Map<String, Object?>> rows;

  setUpAll(() {
    final file = File('specs/verification-rows.json');
    expect(file.existsSync(), isTrue, reason: 'the rows file is missing');
    rows = (jsonDecode(file.readAsStringSync()) as List)
        .cast<Map<String, Object?>>();
  });

  test('every row carries a verdict, a source, and a name in both languages', () {
    final bad = <String>[];
    for (final r in rows) {
      final id = '${r['element']}/${r['id']}';
      if (!_verdicts.contains(r['verdict'])) bad.add('$id: verdict ${r['verdict']}');
      if ('${r['clause']}'.trim().isEmpty) bad.add('$id: no clause');
      if ('${r['nameEn']}'.trim().isEmpty) bad.add('$id: no English name');
      if ('${r['nameAr']}'.trim().isEmpty) bad.add('$id: no Arabic name');
    }
    expect(bad, isEmpty, reason: bad.take(10).join('\n'));
  });

  test('no badge says pass or fail over a sentence that says otherwise', () {
    const says = ['NOT COMPUTED', 'NOT APPLICABLE', 'NOT CHECKED', 'CODE SILENT'];
    final bad = <String>[];
    for (final r in rows) {
      if (r['verdict'] != 'PASS' && r['verdict'] != 'FAIL') continue;
      final note = '${r['noteEn'] ?? ''}';
      if (says.any(note.contains)) {
        bad.add('${r['element']}/${r['id']}: ${r['verdict']} over "$note"');
      }
    }
    expect(bad, isEmpty, reason: bad.take(10).join('\n'));
  });

  test('a note is one language, and says each sentence once', () {
    final bad = <String>[];
    for (final r in rows) {
      final note = '${r['noteEn'] ?? ''}';
      if (note.contains(' | ')) {
        bad.add('${r['element']}/${r['id']}: two languages in one note');
      }
      final seen = <String>{};
      for (final part in note.split('. ')) {
        final sentence = part.trim();
        if (sentence.length < 25) continue;
        if (!seen.add(sentence)) {
          bad.add('${r['element']}/${r['id']}: repeats "$sentence"');
        }
      }
    }
    expect(bad, isEmpty, reason: bad.take(10).join('\n'));
  });

  test('a row that did not pass says what fills it, in its own verdict words', () {
    final bad = <String>[];
    for (final r in rows) {
      final wants = _fillPrefixes[r['verdict']];
      if (wants == null) continue;
      final line = '${r['fillInEn'] ?? ''}';
      final id = '${r['element']}/${r['id']}';
      if (line.isEmpty) {
        bad.add('$id: ${r['verdict']} with no line under it');
        continue;
      }
      if (!wants.any(line.startsWith)) {
        bad.add('$id: ${r['verdict']} wearing "$line"');
      }
    }
    expect(bad, isEmpty, reason: bad.take(10).join('\n'));
  });
}
