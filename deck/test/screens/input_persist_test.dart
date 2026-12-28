// The numbers the engineer types are the project's, not the page's.
//
// Four pages kept their fields in controllers and nowhere else: the column
// design, the flat slab, the tie beams and the pile cap. He typed a grade or a
// span, left the page, and every sheet that reads the project was designed on
// the app's own suggestions instead. Each test here types into the page, reads
// the project, then builds the page again from nothing and expects the number
// to be on it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/screens/flat_slab_screen.dart';
import 'package:astruct/screens/foundation/tie_beams_screen.dart';
import 'package:astruct/screens/pile_cap_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project() => Project(
  name: 'P',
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

/// Types into the field at [index], then checks the project holds it and the
/// page shows it again after being built from nothing.
Future<void> _roundTrip(
  WidgetTester tester, {
  required AppState state,
  required Widget Function() page,
  required String module,
  required String key,
  required String typed,
  int index = 0,
  Future<void> Function(WidgetTester tester)? before,
}) async {
  await tester.pumpWidget(_page(state, page()));
  await tester.pumpAndSettle();
  if (before != null) {
    await before(tester);
    await tester.pumpAndSettle();
  }

  await tester.enterText(find.byType(TextField).at(index), typed);
  await tester.pumpAndSettle();

  expect(
    state.project!.maybeNumber(module, key),
    double.parse(typed),
    reason: '$module.$key did not reach the project',
  );

  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(_page(state, page()));
  await tester.pumpAndSettle();
  // The page opens on its own first mode, so a field that lives behind a mode
  // is reached again the same way it was reached the first time.
  if (before != null) {
    await before(tester);
    await tester.pumpAndSettle();
  }

  final TextField f = tester.widget<TextField>(find.byType(TextField).at(index));
  expect(f.controller!.text, typed, reason: '$module.$key did not come back');
}

void main() {
  late AppState state;

  setUp(() {
    state = AppState(isAr: false, webFonts: false);
    state.openProject(_project());
  });

  tearDown(() => state.dispose());

  testWidgets('the column page: the grade he types is the project grade',
      (WidgetTester tester) async {
    await _roundTrip(
      tester,
      state: state,
      page: () => const ColumnsScreen(),
      module: 'columns',
      key: 'fcu',
      typed: '35',
      // The four numbers live on the engineer's-section side of the page now:
      // the engine side reads the building's grades and has no fields.
      before: (WidgetTester tester) async {
        await tester.tap(find.text('I have a section').first);
      },
    );
  });

  testWidgets('the flat slab page: the span he types is the project span',
      (WidgetTester tester) async {
    await _roundTrip(
      tester,
      state: state,
      page: () => const FlatSlabScreen(),
      module: 'flatSlab',
      key: 'spanX',
      typed: '7.5',
    );
  });

  testWidgets('the flat slab page judges nothing before the numbers are his',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_page(s, const FlatSlabScreen()));
    await tester.pumpAndSettle();

    // The results tab, opened on a page nobody has filled in: every field still
    // holds the app's suggestion, so there is nothing here that is his to fail.
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    expect(find.text('Still needs inputs'), findsOneWidget,
        reason: 'the results are judged on numbers the app wrote itself');
    expect(find.textContaining('FAIL'), findsNothing,
        reason: 'a red verdict on the app\'s own defaults reads as his slab');

    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();
    expect(find.text('Still needs inputs'), findsOneWidget);
  });

  testWidgets('the tie beam page: the width he types is the project width',
      (WidgetTester tester) async {
    await _roundTrip(
      tester,
      state: state,
      page: () => const TieBeamsScreen(),
      module: 'tieBeams',
      key: 'width',
      typed: '300',
    );
  });

  testWidgets('the pile cap page: the length he types is the project length',
      (WidgetTester tester) async {
    await _roundTrip(
      tester,
      state: state,
      page: () => const PileCapScreen(),
      module: 'pileCap',
      key: 'length',
      typed: '4800',
    );
  });
}
