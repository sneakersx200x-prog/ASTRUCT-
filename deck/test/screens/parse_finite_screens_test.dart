// A field holding NaN or Infinity reads as not entered, on the page.
//
// `double.tryParse` answers NaN and Infinity for those two words instead of
// null, so a page used to design on a number nobody typed: the tank page on a
// field reading Infinity, the flat slab on a thickness reading NaN. The gate in
// `number_input.dart` turns both into null, and these two pages are the run
// that shows it: the project holds no number, the page says the check is not
// computed or the drawing is not drawn, nothing prints NaN, and nothing throws.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/flat_slab_screen.dart';
import 'package:astruct/screens/tank_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project() => Project(
      name: 'gate',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5],
          'ySpans': <double>[6, 6],
          'floors': 2,
          'storeyHeights': <double>[3.0, 3.0],
          'columnSideM': 0.5,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
      },
    );

Widget _page(AppState state, Widget child) => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: Scaffold(body: child),
      ),
    );

/// Every word a `Text` prints, so an assertion can look for `NaN` on the page
/// without catching the field that holds what was typed.
List<String> _printed(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((Text t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .toList();

void main() {
  late AppState state;

  setUp(() {
    state = AppState(isAr: false, webFonts: false);
    state.openProject(_project());
  });

  tearDown(() => state.dispose());

  testWidgets('the tank page: Infinity is not a width, and the page says so',
      (WidgetTester tester) async {
    await tester.pumpWidget(_page(state, const TankScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey<String>('tank-b')), 'Infinity');
    await tester.pumpAndSettle();

    // Nothing threw, the project holds no number, and no row prints the word.
    expect(tester.takeException(), isNull);
    expect(state.project!.maybeNumber('tank', 'b'), isNull,
        reason: 'the project took Infinity as a width');
    expect(
      _printed(tester).where((String s) => s.contains('Infinity') || s.contains('NaN')),
      isEmpty,
      reason: 'a row printed the word the field held',
    );
    // b is not a number, so the section has no b and the checks say why. The
    // card is below the fold, so the page is scrolled to it first.
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.textContaining('Not computed'), findsWidgets);
  });

  testWidgets('the flat slab page: a thickness reading NaN is not a thickness',
      (WidgetTester tester) async {
    await tester.pumpWidget(_page(state, const FlatSlabScreen()));
    await tester.pumpAndSettle();

    // The section tab's fifth field is the thickness. The text is put on the
    // controller the way a stored project value arrives, past the field's own
    // digit filter: a file written by an older build can hold the word.
    final TextField thickness = tester.widget<TextField>(find.byType(TextField).at(4));
    expect(thickness.controller!.text, '200', reason: 'the field order moved');
    thickness.controller!.text = 'NaN';

    // One keystroke in another field rebuilds the page, which is what a
    // reader's edit does.
    await tester.enterText(find.byType(TextField).at(0), '7.5');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      _printed(tester).where((String s) => s.contains('NaN')),
      isEmpty,
      reason: 'a row printed NaN',
    );
    expect(find.textContaining('Not drawn: Thickness t'), findsOneWidget,
        reason: 'the page did not name the field it cannot read');
    // A page that read the word as a number would have written it into the
    // project, and every sheet below this one would have designed on it.
    expect(state.project!.maybeNumber('flatSlab', 'thickness'), isNull,
        reason: 'the project holds a thickness the page read as NaN');
  });
}
