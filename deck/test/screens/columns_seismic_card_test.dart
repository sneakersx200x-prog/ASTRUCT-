// The seismic detailing card on the columns screen.
//
// column_seismic_detail.dart carried cl 6-8-2-2-3 and cl 6-8-2-3-2 row by row
// and no screen called it. Two states are pinned here, both known before the
// page is built: a project that states a moment frame of limited ductility gets
// the limited block, and a project that states nothing gets "not stated" - the
// page does not decide the frame for the engineer.
import 'package:flutter/material.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/column_seismic_text.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project({bool seismicFrame = true, bool stateIt = true}) => Project(
      name: 'b501q',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5, 5],
          'ySpans': <double>[4, 4, 4],
          'floors': 5.0,
          'storeyHeights': <double>[3.5, 3, 3, 3, 3],
          'columnSideM': 0.5,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
        // The building's loads: without them no beam line carries a moment,
        // the frame analysis reaches no column, and the screen has no design to
        // detail. A project of 0 columns proves nothing about the card.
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
        'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
        'column': <String, dynamic>{'ke': 1.0},
        if (stateIt)
          'seismic': <String, dynamic>{
            kSeismicInputKey: encodeSeismicInput(
              SeismicInput(
                // A moment frame carries the ductility levels; a simple frame
                // of shear frames does not, and that is the clause's own
                // condition - not a choice made here.
                system: seismicFrame
                    ? StructuralSystem.momentFrames
                    : StructuralSystem.simpleFramesRcShearFrames,
                ductility: DuctilityLevel.limited,
              ),
            ),
          },
      },
    );

Future<void> _pump(WidgetTester tester, Project p) async {
  // Tall enough that the whole detailing block is laid out: the rows below the
  // heading are built only when they are on screen, and a row that was never
  // laid out is not a row the page refused to print.
  await tester.binding.setSurfaceSize(const Size(400, 4000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final AppState state = AppState(webFonts: false);
  addTearDown(state.dispose);
  state.openProject(p);
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const Scaffold(body: ColumnsScreen()),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('a stated moment frame gets the limited-ductility block',
      (WidgetTester tester) async {
    await _pump(tester, _project());

    final String heading = columnSeismicText('column_seismic.h_limited');
    await tester.scrollUntilVisible(find.text(heading), 400,
        scrollable: find.byType(Scrollable).first);
    expect(find.text(heading), findsWidgets,
        reason: 'the detailing block is not on the page');

    // A known row: f_cu = 30 is not below 25, so the clause's first requirement
    // passes on this project and the page says so.
    // The row's name goes through CheckRow's isolate marks (U+2068/U+2069), so
    // an exact-text match cannot see it; the row itself is on the page.
    expect(
      find.textContaining(columnSeismicText('column_seismic.fcu_min')),
      findsWidgets,
    );
    // The verdict word is isolate-wrapped too (CheckRow line 82).
    expect(find.textContaining(tr('PASS')), findsWidgets);
  });

  testWidgets('a project that states no frame says so, and claims nothing',
      (WidgetTester tester) async {
    await _pump(tester, _project(stateIt: false));

    final String heading = columnSeismicText('column_seismic.h_not_stated');
    await tester.scrollUntilVisible(find.text(heading), 400,
        scrollable: find.byType(Scrollable).first);
    expect(find.text(heading), findsWidgets);
    expect(find.text(columnSeismicText('column_seismic.h_limited')),
        findsNothing,
        reason: 'the page claimed a clause nobody stated');
  });

  testWidgets('a system that is not a moment frame is named as such',
      (WidgetTester tester) async {
    await _pump(tester, _project(seismicFrame: false));

    final String heading = columnSeismicText('column_seismic.h_not_seismic');
    await tester.scrollUntilVisible(find.text(heading), 400,
        scrollable: find.byType(Scrollable).first);
    expect(find.text(heading), findsWidgets);
    // The parent's wording: the detailing clauses are not governing, not that
    // the column has no seismic requirements at all.
    expect(heading.toLowerCase(), contains('moment frame'));
  });
}
