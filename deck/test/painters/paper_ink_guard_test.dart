// A drawing on a sheet of paper is drawn with the paper's ink.
//
// The family of defects this holds shut: a painter fills its own paper white
// (or hands a white card to the screen) and then draws the members with
// `t.text`. On the light theme that is near-black on white. On the dark theme
// `t.text` is near-white, and every member drawn with it is a white line on a
// white sheet - drawn, placed and gone. It happened three times in one day:
// the column section's outline and dimensions, the footing's grid, and the
// quantities page's plan and elevation.
//
// This reads the painters' source, because the rule is about where the ink
// comes from, and a rendered picture cannot say whether a dark line was drawn
// in the paper's ink or in a theme colour that happens to be dark that day.
@Tags(<String>['guard'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The colours a painter uses to fill the sheet it draws on. A painter that
/// fills one of these and then inks with a theme token is the defect.
const List<String> paperFills = <String>[
  '0xFFFFFFFF',
  'Colors.white',
  'PdfColors.white',
];

/// Theme-derived ink. Each of these is a colour that follows the app's theme,
/// so on the dark theme it is a light line.
final RegExp themeInk = RegExp(r'\bt\.(text|muted|faint|border|borderStrong)\b');

void main() {
  test('a painter that fills its paper white inks with the paper, not the theme',
      () {
    final Directory dir = Directory('lib/painters');
    final List<String> offences = <String>[];
    for (final FileSystemEntity e in dir.listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String src = e.readAsStringSync();
      final bool fillsPaper = paperFills.any(src.contains);
      if (!fillsPaper) continue;
      // A paper that follows the surface - `screen ? t.surface : white` - is
      // the rule and not the defect: on the screen the sheet IS the card, so
      // the card's own ink is the right ink. The defect is a paper fixed to
      // white while the ink still follows the theme.
      // The report's own sheet: white paper, and the report hands in its light
      // tokens. Those files are not a screen, and the sheet is meant to be
      // white.
      if (src.contains('PictureRecorder') ||
          src.contains('DrawingScale.onSheet')) {
        continue;
      }
      if (src.contains('screen ? t.surface') ||
          src.contains('screen\n            ? t.surface')) {
        continue;
      }
      final Iterable<Match> hits = themeInk.allMatches(src);
      if (hits.isEmpty) continue;
      final Set<String> tokens = hits.map((Match m) => m.group(0)!).toSet();
      offences.add('${e.path}: ${tokens.join(', ')}');
    }
    expect(
      offences,
      isEmpty,
      reason: 'a painter fills its paper white and inks with the theme, so on '
          'the dark theme the ink is a light line on a light sheet:\n'
          '${offences.join('\n')}',
    );
  });

  test('the plan canvas is not inked by the theme when it sits on paper', () {
    final String src = File('lib/plan_editor/plan_canvas.dart').readAsStringSync();
    // It is used on the dark page as well, so it may read the theme - but the
    // call site that puts it on a white sheet must give it the paper's tokens.
    final String call =
        File('lib/screens/results/quantities_screen.dart').readAsStringSync();
    final int at = call.indexOf('PlanCanvas(');
    expect(at, greaterThan(-1));
    // The sheet helper is defined above the widget and used at each sheet, so
    // the file has to hold it and it has to be used before the canvas is
    // placed. The distance is not fixed: the widget tree around the canvas
    // moves whenever the page is edited.
    expect(
      call.contains('_paper('),
      isTrue,
      reason: 'the plan canvas is placed on a white sheet without the paper\'s '
          'tokens (${src.length > 0 ? 'quantities_screen.dart' : ''})',
    );
    expect(
      call.indexOf('_paper(') < at,
      isTrue,
      reason: 'the paper helper is not used before the canvas is placed',
    );
  });
}
