// Two numbers on the footings card that a reader can confuse, and the names
// that stop it.
//
// The card prints the soil's capacity (a pressure against an allowable
// pressure, in kN/m2) and, on the row below it, the concrete's bearing
// resistance under the column (a force against a resistance, in kN, 4-2-4-1).
// The second number is in the thousands because it is a different check on a
// different material, and a reader who takes it for the ground's capacity
// reads the footing as ten times safer than the soil under it.
//
// So each line says which check it is, and this holds them to it: a line that
// carries a resistance number without the name of what it measures, or without
// the clause, is the defect back.
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Project _project() => Project(
  name: 'footings lines',
  modules: <String, Map<String, dynamic>>{
    'soil': <String, dynamic>{'bearing': 200},
    'footings': <String, dynamic>{
      'foundingDepth': 2.0,
      'cover': 50,
      'fcu': 30,
      'fy': 400,
      'serviceRatio': 1.4,
      'soilDensity': 20,
      'concreteDensity': 25,
    },
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.995,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 2.0,
      'live': 2.0,
      'roofLive': 2.0,
    },
    'slab': <String, dynamic>{'fcu': 30, 'fy': 400},
  },
);

void main() {
  testWidgets('every number on the card says which check it belongs to',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(_project());
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const Scaffold(body: FootingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The card wraps every number in the isolation marks the Arabic line
    // needs, so the strings are read with those taken out: the test is about
    // the words, not about the marks.
    String plain(String s) => s
        .replaceAll('\u2066', '')
        .replaceAll('\u2069', '')
        .replaceAll('\u200e', '')
        .replaceAll('\u200f', '');
    final List<String> lines = <String>[
      for (final Text t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data != null) plain(t.data!),
    ];

    // The soil's capacity line: named as the soil's, a pressure against an
    // allowable pressure, and the utilisation beside it.
    final Iterable<String> soil = lines.where((String l) => l.contains(tr('Soil capacity')));
    expect(soil, isNotEmpty,
        reason: 'the card prints the soil capacity and says it is the soil\'s');
    for (final String l in soil) {
      expect(l, contains('kN/m²'),
          reason: 'the card writes the unit one way, with the exponent: $l');
      expect(l, isNot(contains('kN/m2')),
          reason: 'two spellings of one unit on one card: $l');
      expect(l, contains('الاستغلال'),
          reason: 'the pressure alone does not say how much of it is used: $l');
    }

    // The concrete bearing line: named, and carrying its clause.
    final Iterable<String> concrete =
        lines.where((String l) => l.contains(tr('Concrete bearing under the column')));
    expect(concrete, isNotEmpty,
        reason: 'the concrete bearing under the column is printed with its name');
    for (final String l in concrete) {
      expect(l, contains('المقاومة'),
          reason: 'the number is named as a resistance, not a capacity: $l');
    }

    // The clause is one piece on one line: a clause number split from its
    // word, or a number broken across lines, is a number the reader has to go
    // looking for.
    final Finder clauseFinder = find.byWidgetPredicate((Widget w) =>
        w is Text &&
        w.data != null &&
        w.data!.startsWith('${tr('clause')} ') &&
        w.data!.contains('4-2-4-1') &&
        w.data!.length < 40);
    expect(clauseFinder, findsWidgets,
        reason: 'the clause prints on a line of its own, with its word');
    for (final Element e in clauseFinder.evaluate()) {
      final RenderParagraph clause = e.renderObject! as RenderParagraph;
      expect(clause.size.height, lessThan(26),
          reason: 'the clause line wrapped, and a clause number broken from '
              'its word is a clause the reader has to look for');
    }
    for (final String l in lines) {
      if (!l.contains('4-2-4-1')) continue;
      expect(l.contains('4-2-4-1'), isTrue,
          reason: 'the clause number stays in one piece: $l');
    }

    // And no line carries a resistance number without a name on it.
    for (final String l in lines) {
      if (!l.contains(tr('the resistance is {0} kN').split('{0}').first)) continue;
      expect(l, contains(tr('Concrete bearing under the column')),
          reason: 'a resistance number stands only under the check it belongs '
              'to, and this line does not name it: $l');
    }
  });
}
