// A page that prints a count where the reader needs a state.
//
// The column screen's subtitle read `(design?.activeColumns ?? 0) == 0 ? '0
// columns' : …`, so "no design yet", "being computed" and "a design that came
// back with no rows" all printed the same zero. A reader takes a zero as a fact
// about the building - no columns - and the design's own sentence, which names
// what is missing, was never read.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The project the walk uses: a grid, both grades, every load, and no cover.
/// The cover is the one input the column design refuses to run without, and
/// the refusal is the sentence the page had to print.
Project _project() => Project(name: 'chain', modules: <String, Map<String, dynamic>>{
      'model': <String, dynamic>{
        'beamWidthM': 0.377,
        'slabThicknessM': 0.377,
        'columnSideM': 0.377,
        'storeyHeightM': 3.0,
        'storeyHeights': <double>[3.0, 3.0],
        'floors': 2,
        'xSpans': <double>[7.37, 7.37],
        'ySpans': <double>[7.37],
      },
      'loads': <String, dynamic>{
        'live': 2.0,
        'finishes': 1.5,
        'plaster': 0.5,
        'partitions': 1.0,
        'extra': 0.5,
        'gConc': 25.0,
        'roofFinishes': 1.0,
        'roofLive': 1.0,
      },
      'slab': <String, dynamic>{
        'xSpans': <double>[7.37, 7.37],
        'ySpans': <double>[7.37],
        'fcu': 30.0,
        'fy': 400.0,
      },
      'soil': <String, dynamic>{'bearing': 150.0, 'foundingDepth': 1.5, 'unitWeight': 18.0},
    });

Widget _host(Widget child, AppState s) => AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: Scaffold(body: child),
      ),
    );

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('a design with no rows says why, and does not print a bare zero',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 2400));
    final AppState s = AppState(webFonts: false)..openProject(_project());
    await tester.pumpWidget(_host(const ColumnsScreen(), s));
    await tester.pump();
    final List<String> texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text w) => w.data ?? w.textSpan?.toPlainText() ?? '')
        .toList();
    // ignore: avoid_print
    print('PROBE[subtitle]<<${texts.take(2).join(' | ')}>>');
    // The subtitle, not the page: "the concrete cover" also appears in the
    // cover card's own row, so a page-wide search passed on the wrong line -
    // the same mistake as reading the field's hint instead of its value.
    final String subtitle =
        texts.firstWhere((String t) => t.contains('floors'), orElse: () => '');
    expect(subtitle, contains('the concrete cover'),
        reason: 'the subtitle does not say what the design is missing: '
            '"$subtitle"');
    expect(subtitle.contains('0 columns'), isFalse,
        reason: 'the subtitle prints a count over a design that has no rows '
            'and knows why: "$subtitle"');
  });
}
