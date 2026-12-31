// A white sheet in a screen is a promise about its ink.
//
// The defect this is for, four times over: a surface that is paper - white and
// fixed - with its ink taken from the theme. In the dark theme the theme's ink
// is near white, and white on white is a drawing that is not there.
//
// The pixel guard in paper_ink_in_dark_test measures the page it can pump. This
// one is the rule behind it, so the next screen written tomorrow does not have
// to be pumped to be caught: a `Colors.white` in `lib/screens` is allowed only
// with one of the two answers that make it right -
//
//   * the sheet is wrapped in a light theme (`Brightness.light`), so the ink
//     read from the theme inside it is dark; or
//   * the drawing is given a literal ink (`ink: const Color(0xFF111111)`), so
//     no theme is consulted at all.
//
// A white surface with neither is the defect, and it is the only shape that
// fails here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every `Colors.white` in [source], with the text of the call it sits in.
List<String> _whiteSites(String source) {
  final RegExp white = RegExp(r'Colors\.white');
  final List<String> out = <String>[];
  for (final RegExpMatch m in white.allMatches(source)) {
    final int start = source.lastIndexOf('(', m.start);
    final int end = source.indexOf(')', m.end);
    out.add(start == -1 || end == -1
        ? source.substring(m.start)
        : source.substring(start, end + 1));
  }
  return out;
}

/// True when the file gives its drawing an ink that is not the theme's.
bool _literalInk(String source) {
  // `ink:` followed by a colour literal, not a token: `t.ink`, `tokens.ink`,
  // `context.tokens` and a parameter named `ink` are all the theme's.
  final RegExp literal =
      RegExp(r'\bink\s*:\s*(?:const\s+)?Color\(0x[0-9A-Fa-f]{8}\)');
  return literal.hasMatch(source);
}

/// The rule, on one file's source. Null means the file is right.
String? offender(String path, String source) {
  if (!source.contains('Colors.white')) return null;
  if (source.contains('Brightness.light')) return null;
  if (_literalInk(source)) return null;
  return '$path: a white sheet with neither a light theme around it nor a '
      'literal ink for it - the drawing takes its colour from the theme and '
      'prints white on white';
}

void main() {
  test('no white sheet in lib/screens is left with the theme\'s ink', () {
    final List<String> bad = <String>[];
    for (final FileSystemEntity e in Directory('lib/screens').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String? why = offender(e.path, e.readAsStringSync());
      if (why != null) bad.add(why);
    }
    expect(bad, isEmpty,
        reason: 'a white sheet needs a light theme or a literal ink:\n'
            '${bad.join('\n')}');
  });

  // The rule has to be able to say no, or it is a comment. These are the two
  // shapes it must pass and the one it must fail, written out.
  test('the rule passes the two right shapes and fails the wrong one', () {
    expect(
        offender('a.dart', '''
Container(color: Colors.white, child: child)
Widget _paper(Widget c) => Theme(
  data: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
  child: c);
'''),
        isNull,
        reason: 'a sheet wrapped in a light theme is right');
    expect(
        offender('b.dart', '''
Container(color: Colors.white,
  child: CustomPaint(painter: P(ink: const Color(0xFF111111),
    paperColor: Colors.white)))
'''),
        isNull,
        reason: 'a sheet given a literal ink is right');
    final String? wrong = offender('c.dart', '''
Container(color: Colors.white,
  child: CustomPaint(painter: P(t: tokens, paperColor: Colors.white)))
''');
    expect(wrong, isNotNull,
        reason: 'a white sheet drawn with the theme\'s tokens is the defect');
    expect(wrong, contains('c.dart'));
  });

  // Two screens in the app hold a fixed white paper. One is measured in
  // pixels; the other is not, and this names it rather than leaving it silent.
  // `plate_sheets_screen`'s sheet only exists after the page draws the set, and
  // a widget test that presses that button writes PDFs - so its sheet is
  // covered by the rule above (a literal ink) and not by a pixel measurement.
  test('the screens with a fixed paper are the two that were audited', () {
    final List<String> screens = <String>[
      for (final FileSystemEntity e in Directory('lib/screens').listSync(recursive: true))
        if (e is File &&
            e.path.endsWith('.dart') &&
            e.readAsStringSync().contains('Colors.white'))
          e.path.split('/').last,
    ]..sort();
    expect(screens, <String>['plate_sheets_screen.dart', 'quantities_screen.dart'],
        reason: 'a third screen grew a white sheet: it needs a line here and a '
            'pixel measurement in paper_ink_in_dark_test, or the rule above is '
            'the only thing watching it');
  });
}
