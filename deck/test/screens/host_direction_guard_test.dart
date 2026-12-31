// A test that draws an Arabic page gives it the direction the app gives it.
//
// The app wraps every page in one Directionality, chosen by the language
// (lib/app.dart): `s.isAr ? TextDirection.rtl : TextDirection.ltr`. A test host
// that sets `isAr: true` and stops there builds the same words in the other
// direction - a page the user never sees. Two things follow, and both are
// silent: a golden is not a picture of the screen, and a layout defect that
// only shows in RTL cannot be seen at all.
//
// The baseline is the files that were already in that shape when the rule was
// written. It may only shrink: a file that stops offending must be taken out of
// it, and a new file that starts offending fails here by name.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The file draws a page, in Arabic, and does not set the direction.
String? offender(String path, String source) {
  if (!source.contains('pumpWidget')) return null;
  // The language the file draws in. A session override wins over the state the
  // fixture opens - `useLanguageForSession('en')` makes an English page out of
  // a fixture whose AppState says isAr: true, and that page is right as it is.
  final bool arabic = source.contains("useLanguageForSession('ar')") ||
      (!source.contains("useLanguageForSession('en')") &&
          (source.contains('isAr: true') ||
              source.contains("currentLanguage = 'ar'")));
  if (!arabic) return null;
  if (source.contains('TextDirection.rtl') ||
      source.contains('Directionality(')) {
    return null;
  }
  return path;
}

void main() {
  test('every Arabic page in the tests is laid out in the app\'s direction',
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
    for (final FileSystemEntity e
        in Directory('test').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String? why = offender(e.path, e.readAsStringSync());
      if (why != null) found.add(why);
    }

    final List<String> fresh = found.difference(baseline).toList()..sort();
    final List<String> gone = baseline.difference(found).toList()..sort();

    expect(
      fresh,
      isEmpty,
      reason: 'these files draw an Arabic page without the direction the app '
          'gives it, so the page they measure is not the page the user sees. '
          'Wrap the host in Directionality(textDirection: TextDirection.rtl), '
          'the way lib/app.dart does:\n${fresh.join('\n')}',
    );
    expect(
      gone,
      isEmpty,
      reason: 'these files are in the baseline and no longer offend: take them '
          'out, so the list keeps shrinking and keeps meaning something:\n'
          '${gone.join('\n')}',
    );
  });

  // The rule has to be able to say no. Three shapes: the defect, the fix, and a
  // file that draws nothing (a store or engine test that happens to mention the
  // language and is not a page at all).
  test('the rule names the defect and passes the fix', () {
    expect(
        offender('a_test.dart', '''
await tester.pumpWidget(MaterialApp(
  theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
  home: const WindScreen(),
));
'''),
        'a_test.dart');
    expect(
        offender('b_test.dart', '''
await tester.pumpWidget(MaterialApp(
  theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
  builder: (BuildContext c, Widget? child) => Directionality(
    textDirection: TextDirection.rtl, child: child ?? const SizedBox.shrink()),
  home: const WindScreen(),
));
'''),
        isNull);
    expect(
        offender('c_test.dart', '''
final AppState app = AppState(isAr: true, webFonts: false);
expect(app.project, isNull);
'''),
        isNull);
  });
}
