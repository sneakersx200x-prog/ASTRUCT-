// A test that draws an Arabic page gives it the direction the app gives it.
//
// The app wraps every page in one Directionality, chosen by the language
// (lib/app.dart): `s.isAr ? TextDirection.rtl : TextDirection.ltr`. A test host
// that sets `isAr: true` and stops there builds the same words in the other
// direction - a page the user never sees. Two things follow, and both are
// silent: a golden is not a picture of the screen, and a layout defect that
// only shows in RTL cannot be seen at all.
//
// The unit is the test, not the file. A file can hold an English widget test and
// an Arabic engine test, and a file-level rule counted the whole file once - so
// two bad hosts in one file were one finding, and an Arabic engine test made an
// English page look guilty. Both errors were measured before this was written:
// 23 files, 115 tests.
//
// The baseline is the tests that were already in that shape. It may only
// shrink: a test that stops offending must be taken out, and a new one fails
// here by name.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every test block that draws a page, in Arabic, without the direction.
List<String> offenders(String path, String source) {
  final List<String> out = <String>[];
  final List<int> starts = <int>[
    for (final RegExpMatch m
        in RegExp(r'^\s{2}(?:testWidgets|test)\(', multiLine: true)
            .allMatches(source))
      m.start,
  ];
  for (int i = 0; i < starts.length; i++) {
    final int from = starts[i];
    final int to = i + 1 < starts.length ? starts[i + 1] : source.length;
    final String body = source.substring(from, to);
    if (!body.contains('pumpWidget')) continue;
    // A session override wins over the state the fixture opens, so a test that
    // forces English is an English page whatever its AppState says.
    final bool arabic = body.contains("useLanguageForSession('ar')") ||
        (!body.contains("useLanguageForSession('en')") &&
            (body.contains('isAr: true') ||
                body.contains("currentLanguage = 'ar'")));
    if (!arabic) continue;
    if (body.contains('TextDirection.rtl') ||
        body.contains('Directionality(')) {
      continue;
    }
    // A page is often pumped through a helper the file defines once, and the
    // direction lives there. Read the helper, not the call: a test whose host
    // is `_app(...)` with the Directionality inside it draws in the app's
    // direction, and counting it here would report a defect that is not there
    // while the number it inflates hides the ones that are.
    final RegExpMatch? pumped =
        RegExp(r'pumpWidget\(\s*([A-Za-z_][A-Za-z0-9_]*)\(').firstMatch(body);
    if (pumped != null && rtlHosts(source).contains(pumped.group(1))) continue;
    final RegExpMatch? name = RegExp(r"'((?:[^'\\]|\\.)*)'").firstMatch(body);
    out.add('$path :: ${name?.group(1) ?? '?'}');
  }
  return out;
}

/// The file's own host helpers: a function whose body wraps the page in a
/// Directionality. A test that pumps one of these draws in the app's direction
/// whatever its own body says.
Set<String> rtlHosts(String source) {
  final Set<String> out = <String>{};
  final List<RegExpMatch> defs = <RegExpMatch>[
    for (final RegExpMatch m
        in RegExp(r'^(?:Widget|Future<void>|void)\s+([A-Za-z_][A-Za-z0-9_]*)\(',
                multiLine: true)
            .allMatches(source))
      m,
  ];
  for (int i = 0; i < defs.length; i++) {
    final int from = defs[i].start;
    final int to = i + 1 < defs.length ? defs[i + 1].start : source.length;
    final String body = source.substring(from, to);
    if (body.contains('Directionality(') || body.contains('TextDirection.rtl')) {
      out.add(defs[i].group(1)!);
    }
  }
  return out;
}

void main() {
  test('every test that draws an Arabic page draws it in the app\'s direction',
      () {
    final File baselineFile = File('test/screens/host_direction_baseline.txt');
    final Set<String> baseline = baselineFile.existsSync()
        ? baselineFile
            .readAsLinesSync()
            .where((String l) => l.trim().isNotEmpty && !l.trim().startsWith('#'))
            .map((String l) => l.trim())
            .toSet()
        : <String>{};

    final Set<String> found = <String>{};
    int files = 0;
    for (final FileSystemEntity e
        in Directory('test').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      // This file holds test-shaped strings of its own; reading them would make
      // the guard its own first offender.
      if (e.path.endsWith('host_direction_guard_test.dart')) continue;
      files += 1;
      // Trimmed like the baseline is, or a name that ends in a space - a
      // string built across two lines - never matches its own line.
      found.addAll(offenders(e.path, e.readAsStringSync())
          .map((String o) => o.trim()));
    }

    final List<String> fresh = found.difference(baseline).toList()..sort();
    final List<String> gone = baseline.difference(found).toList()..sort();
    // A guard that prints no number cannot be told from one that read nothing:
    // the count is what says the whole test tree was walked.
    print('host direction: $files test files read, ${found.length} tests draw an '
        'Arabic page without the direction, ${baseline.length} in the baseline, '
        '${fresh.length} new, ${gone.length} fixed-and-still-listed');

    expect(
      fresh,
      isEmpty,
      reason: 'these tests draw an Arabic page without the direction the app '
          'gives it, so the page they measure is not the page the user sees. '
          'Wrap the host in Directionality(textDirection: TextDirection.rtl), '
          'the way lib/app.dart does:\n${fresh.join('\n')}',
    );
    expect(
      gone,
      isEmpty,
      reason: 'these tests are in the baseline and no longer offend: take them '
          'out, so the list keeps shrinking and keeps meaning something:\n'
          '${gone.join('\n')}',
    );
  });

  // The rule has to be able to say no, and it has to tell a page from an engine
  // test that merely mentions the language.
  test('the rule names the page and passes the engine test', () {
    expect(
        offenders('a_test.dart', '''
  testWidgets('a page', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      home: const WindScreen(),
    ));
  });
'''),
        hasLength(1),
        reason: 'an Arabic page with no direction is the defect');
    expect(
        offenders('b_test.dart', '''
  testWidgets('a page', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      builder: (BuildContext c, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink()),
      home: const WindScreen(),
    ));
  });
'''),
        isEmpty,
        reason: 'a page in the app\'s direction is right');
    expect(
        offenders('c_test.dart', '''
  test('an engine', () {
    useLanguageForSession('ar');
    final AppState app = AppState(isAr: true, webFonts: false);
    expect(app.project, isNull);
  });
'''),
        isEmpty,
        reason: 'a test that draws nothing is not a page, whatever language it '
            'sets');
  });
}
