// The generators' labels and the plate dictionary are one list: a label added
// to a generator with no Arabic behind it prints English on an Arabic sheet,
// and that is the defect this dictionary exists to end.
//
// The test reads the generators and asks the dictionary for each label it
// finds, so a new one fails here instead of on a printed sheet.
import 'dart:io';

import 'package:astruct/plate_kernel/src/paper.dart' show PlateLanguage;
import 'package:astruct/plate_kernel/src/plate_texts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every label a generator prints has an Arabic entry', () {
    final List<String> files = <String>[
      for (final FileSystemEntity f
          in Directory('lib/plate_kernel/src/generators').listSync())
        if (f.path.endsWith('.dart')) f.path,
      'lib/plate_kernel/claude/bar_schedule_table.dart',
    ];
    final Set<String> labels = <String>{};
    for (final String path in files) {
      final List<String> lines = File(path).readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final RegExpMatch? m = RegExp(r'\btext:\s*(.*)$').firstMatch(lines[i]);
        if (m == null) continue;
        final StringBuffer lit = StringBuffer();
        for (final RegExpMatch q
            in RegExp(r"'((?:[^'\\]|\\.)*)'").allMatches(m.group(1)!)) {
          lit.write(q.group(1));
        }
        var j = i + 1;
        while (lines[i].trimRight().endsWith("'") &&
            j < lines.length &&
            lines[j].trimLeft().startsWith("'")) {
          for (final RegExpMatch q
              in RegExp(r"'((?:[^'\\]|\\.)*)'").allMatches(lines[j])) {
            lit.write(q.group(1));
          }
          j++;
        }
        final String raw = lit.toString();
        if (raw.isEmpty) continue;
        // A label with a slot in it: the slot is a value and is not part of
        // the dictionary key.
        final String decoded = raw.replaceAllMapped(
          RegExp(r'\\u([0-9a-fA-F]{4})'),
          (Match m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)),
        );
        final String norm = decoded
            .replaceAll(RegExp(r'\$\{[^}]*\}'), '{}')
            .replaceAll(RegExp(r'\$[A-Za-z][A-Za-z0-9_]*'), '{}');
        final String lettersOnly = decoded
            .replaceAll(RegExp(r'\$\{[^}]*\}'), '')
            .replaceAll(RegExp(r'\$[A-Za-z][A-Za-z0-9_]*'), '');
        final List<String> words =
            RegExp(r'[A-Za-z]{2,}').allMatches(lettersOnly).map((RegExpMatch m) => m.group(0)!).toList();
        if (words.isEmpty) continue;
        if (words.length == 1 && words.first.length <= 3) continue;
        labels.add(norm);
      }
      for (final RegExpMatch h
          in RegExp(r"head: '([^']*)'").allMatches(File(path).readAsStringSync())) {
        labels.add(h.group(1)!);
      }
    }
    expect(labels.length, greaterThan(20), reason: 'the generators were read');
    final List<String> missing = <String>[
      for (final String l in labels)
        if (plateText(l, PlateLanguage.arabic) == l) l,
    ]..sort();
    expect(missing, isEmpty,
        reason: '${missing.length} label(s) a generator prints have no Arabic '
            'in plate_texts.dart, so an Arabic sheet prints them in English:\n'
            '${missing.map((String l) => '  · $l').join('\n')}');
  });
}
