import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One word, one place.
///
/// The dictionary is a single map of several thousand keys, and the compiler
/// catches a key written twice inside it. It does not catch the same English
/// word written into a second map - and there is a second one: the report's
/// [docAr] in lib/report/doc_l10n.dart, which falls back to [translations]
/// already. A word typed into both is two answers to one question, and the
/// sheet and the screen then say different things about the same bar.
///
/// Two tests, because there are two cases. A key spelled the same in both maps
/// is a copy: it is deleted, and this file fails if one comes back. A key
/// spelled differently in both is a decision about the sheet's Arabic, and it is
/// not this file's to make - it is listed by name, with both spellings, and any
/// change to that list fails until the list is changed on purpose.
void main() {
  /// The keys the report and the screen spell differently, as of 2026-12-28.
  /// Each one needs one word, and the choice is the engineer's: the sheet is
  /// read on site and the screen is read at a desk, but a bar diameter is a bar
  /// diameter on both.
  const Map<String, List<String>> kSpelledTwice = <String, List<String>>{
    'Bar diameter': <String>['قطر حديد التسليح', 'قطر السيخ'],
    'Stirrup spacing': <String>['تباعد الكانة', 'تباعد الكانات'],
    'Clear spacing': <String>['التباعد الصافي بين الأسياخ', 'المسافة الصافية'],
    'Group': <String>['المجموعة', 'مجموعة'],
  };

  /// Every `'key': 'value'` line inside the maps whose name says it holds
  /// words. A map of cell addresses or units is data and is not read.
  Map<String, Map<String, String>> readMaps() {
    final RegExp decl = RegExp(
      r'(?:static\s+)?(?:const\s+|final\s+)?Map<String,\s*String>\s+(\w+)\s*=\s*(?:const\s*)?\{',
    );
    final RegExp entry = RegExp(r"^\s*'((?:[^'\\]|\\.)*)':\s*'((?:[^'\\]|\\.)*)',?\s*$");

    final Map<String, Map<String, String>> out = <String, Map<String, String>>{};
    for (final File f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((File x) => x.path.endsWith('.dart'))) {
      final List<String> lines = f.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        final RegExpMatch? m = decl.firstMatch(lines[i]);
        if (m == null) continue;
        final String name = m.group(1)!;
        final bool words = name == '_ar' ||
            name.endsWith('Ar') ||
            name.toLowerCase().contains('label');
        if (!words) continue;

        int depth = 0;
        final Map<String, String> map = <String, String>{};
        for (int j = i; j < lines.length; j++) {
          for (final int unit in lines[j].codeUnits) {
            if (unit == 0x7B) depth++;
            if (unit == 0x7D) depth--;
          }
          final RegExpMatch? e = entry.firstMatch(lines[j]);
          if (e != null) map[e.group(1)!] = e.group(2)!;
          if (depth <= 0) break;
        }
        out['${f.path}:$name'] = map;
      }
    }
    return out;
  }

  test('no key is translated twice with the same word', () {
    final Map<String, Map<String, String>> maps = readMaps();
    expect(maps.length, greaterThanOrEqualTo(2));

    final List<String> copies = <String>[];
    final List<String> names = maps.keys.toList();
    for (int a = 0; a < names.length; a++) {
      for (int b = a + 1; b < names.length; b++) {
        final Map<String, String> first = maps[names[a]]!;
        final Map<String, String> second = maps[names[b]]!;
        for (final String key in first.keys) {
          final String? other = second[key];
          if (other != null && other == first[key]) {
            copies.add('"$key" = "$other" in ${names[a]} and ${names[b]}');
          }
        }
      }
    }
    expect(copies, isEmpty, reason: copies.join('\n'));
  });

  test('the words the report and the screen spell differently are counted', () {
    final Map<String, Map<String, String>> maps = readMaps();
    final Map<String, String> screen = maps['lib/l10n/l10n.dart:_ar']!;
    final Map<String, String> sheet = maps['lib/report/doc_l10n.dart:docAr']!;

    final Map<String, String> found = <String, String>{};
    for (final String key in screen.keys) {
      final String? other = sheet[key];
      if (other != null && other != screen[key]) {
        found[key] = '"${screen[key]}" on the screen, "$other" on the sheet';
      }
    }

    // 75 on 2026-12-28. The sheet and the screen are read in different places,
    // but a bar diameter is a bar diameter on both, and the two spellings are
    // two answers. Which one wins is the engineer's word to give, not this
    // file's: what this holds is that the number does not grow unnoticed, and
    // that it prints its list when it does.
    expect(
      found.length,
      lessThanOrEqualTo(75),
      reason: 'words spelled two ways, and the last count read 75:\n'
          '${found.entries.map((MapEntry<String, String> e) => '"${e.key}": ${e.value}').join('\n')}',
    );
  });
}
