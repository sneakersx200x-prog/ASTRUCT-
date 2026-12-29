// No tashkeel in anything a reader sees.
//
// A damma over a م at 11 px is a dot, and «مُدخلين» reads as «فدخلين»: the
// reader sees a letter that is not there. Diacritics belong to a size the app
// does not use for its hints, so they are not in it at all - and taking them
// out one sentence at a time is how the sentence nobody looked at keeps the
// defect. This test fails on the first one that comes back, anywhere in lib or
// test, so the rule is held by the tree and not by whoever remembers it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// U+064B to U+0652 are the eight vowel marks, and U+0670 is the superscript
/// alef: the nine a small font cannot carry.
final RegExp _tashkeel = RegExp('[\u064b-\u0652\u0670]');

void main() {
  test('no Arabic diacritic in the app, its dictionary or its fixtures', () {
    final List<String> offenders = <String>[];
    for (final String root in <String>['lib', 'test']) {
      final Directory directory = Directory(root);
      if (!directory.existsSync()) continue;
      for (final FileSystemEntity entity in directory.listSync(
        recursive: true,
      )) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        // This file has to name the range it forbids.
        if (entity.path.endsWith('no_tashkeel_test.dart')) continue;
        final String text = entity.readAsStringSync();
        final int at = text.indexOf(_tashkeel);
        if (at < 0) continue;
        final int line = '\n'.allMatches(text.substring(0, at)).length + 1;
        offenders.add('${entity.path}:$line');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'diacritics read as stray dots below 12 px; strip them: '
          '${offenders.join(', ')}',
    );
  });
}
