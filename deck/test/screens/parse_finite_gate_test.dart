// The gate is the only way a screen reads a number.
//
// `double.tryParse('NaN')` is NaN, not null, and `double.tryParse('Infinity')`
// is Infinity. A screen that calls it directly hands the engine a number nobody
// typed, and the page either prints NaN rows or throws
// `Unsupported operation: Infinity or NaN toInt` at the first `.round()`.
//
// This test reads the source and fails on a bare `.tryParse` anywhere in `lib`,
// so a field added next month cannot quietly reopen the hole. The files below
// are the ones that parse something that is not a field's number, each with the
// reason it is allowed to; a new entry needs its own reason.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Files that may call `double.tryParse`, and why.
const Map<String, String> _allowed = <String, String>{
  // The gate itself. This is the one place the raw call belongs.
  'lib/engine/input/tools/number_input.dart': 'the gate reads the raw call',
  // A row's number is read into NaN on purpose: NaN is how this file says "the
  // project does not hold one", and its own callers ask `.isFinite`.
  'lib/plan_editor/plan_source.dart': 'NaN is the deliberate "not held" mark',
  // The correction path reads a number out of a sentence with a digits-only
  // expression: `[0-9]+(?:[.][0-9]+)?` cannot spell NaN or Infinity.
  'lib/assistant/assistant_answer.dart': 'digits-only expression, no words',
  // Text off a drawing: a bar mark, a label, a version string. Not a field.
  'lib/plate_kernel/src/bbs/shape_sketch.dart': 'a bar mark off a shape',
  'lib/plate_kernel/src/verify.dart': 'an override written on a plate',
  'lib/report/report_shell.dart': 'a number read out of printed text',
  'lib/report/shop_sheet.dart': 'a label that may already be a number',
  'lib/splash/health.dart': 'the expected version string',
};

/// `<receiver>.tryParse(` — the receiver is what decides whether this is a
/// number reader at all. `int.tryParse` answers null for 'NaN' and for
/// 'Infinity', and `DateTime.tryParse` reads a date, so neither can open this
/// hole and both are left alone.
final RegExp _call = RegExp(r'(\w+)\.tryParse\(');

void main() {
  test('no screen reads a number with a bare tryParse', () {
    final List<String> bare = <String>[];
    final List<File> files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((File f) => f.path.endsWith('.dart'))
        .toList();

    for (final File f in files) {
      final String path = f.path.replaceAll('\\', '/');
      final List<String> lines = f.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        final String line = lines[i];
        // A comment may name the call; it cannot make it.
        if (line.trimLeft().startsWith('//') || line.trimLeft().startsWith('///')) {
          continue;
        }
        for (final RegExpMatch m in _call.allMatches(line)) {
          if (m.group(1) == 'int' || m.group(1) == 'DateTime') continue;
          if (_allowed.containsKey(path)) continue;
          bare.add('$path:${i + 1}  ${line.trim()}');
        }
      }
    }

    expect(
      bare,
      isEmpty,
      reason: 'a number read with a bare tryParse reads NaN and Infinity as '
          'numbers. Read it with parseFinite from '
          'lib/engine/input/tools/number_input.dart, or add the file to '
          '_allowed in this test with the reason its number is not a field\'s:\n'
          '${bare.join('\n')}',
    );
  });

  test('every screen number goes through the gate', () {
    // The count is not the point; the list is. It prints the sites, so a reader
    // can see the screens that were converted and the one that was missed.
    final List<String> sites = <String>[];
    for (final FileSystemEntity e
        in Directory('lib/screens').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        // Both entry points are the gate: `parseFinite` for a value the app
        // already holds, `parseFieldNumber` for a keystroke. A field that
        // reads with neither is the one this counts, and it is the one that
        // reads a word or an Arabic digit as nothing.
        if ((lines[i].contains('parseFinite(') ||
                lines[i].contains('parseFieldNumber(')) &&
            !lines[i].trimLeft().startsWith('//')) {
          sites.add('${e.path}:${i + 1}');
        }
      }
    }
    expect(
      sites.length,
      greaterThanOrEqualTo(36),
      reason: 'the screens read their numbers through the gate in 36 places '
          'when it went in; a screen that stopped is a field that went back to '
          'reading a word as a number. Found: $sites',
    );
    for (final FileSystemEntity e
        in Directory('lib/screens').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String src = e.readAsStringSync();
      if (!src.contains('parseFinite(')) continue;
      expect(
        src.contains("import '") && src.contains('number_input.dart'),
        isTrue,
        reason: '${e.path} calls parseFinite without importing the file it '
            'lives in',
      );
    }
  });
}
