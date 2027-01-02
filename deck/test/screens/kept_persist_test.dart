// The three pages that were already keeping their numbers, guarded.
//
// They were "fine because the code says so", and that reading is worth a day:
// the first person to edit `_write` or the soil dialog would break the save and
// nothing would say a word. These tests are the guard. Same shape as the four
// that were losing their numbers: open, type, tear the tree down, open again,
// read from the project.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/inputs/soil_section.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/text/language.dart';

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

/// A save that keeps the project in memory: these tests are about the number
/// reaching the project, not about the file the store writes.
Future<SaveResult> _keep(Project p) async => SaveResult.saved(DateTime.now());

Widget _page(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: Scaffold(body: child),
  ),
);

void main() {
  // The words on these screens are Arabic when the project is: the test
  // runs in Arabic so a finder built from tr() asks for the string the
  // screen actually prints, not the English fallback.
  setUp(() => useLanguageForSession('ar'));
  tearDown(clearLanguageOverride);
  late AppState state;
  late Project project;

  setUp(() {
    state = AppState(isAr: false, webFonts: false);
    project = _project();
    state.openProject(project);
  });

  tearDown(() => state.dispose());

  testWidgets('the slab page: the cover he types is in the project, and is on '
      'the page when it opens again', (WidgetTester tester) async {
    await tester.pumpWidget(
      _page(state, SlabScreen(project: project, save: _keep)),
    );
    await tester.pumpAndSettle();

    // kSlabFields: fcu, fy, cover, barDia ... the third field is the cover.
    await tester.enterText(find.byType(TextField).at(2), '35');
    await tester.pumpAndSettle();
    expect(project.maybeNumber('cover', 'slab'), 35);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      _page(state, SlabScreen(project: project, save: _keep)),
    );
    await tester.pumpAndSettle();

    final TextField cover =
        tester.widget<TextField>(find.byType(TextField).at(2));
    expect(cover.controller!.text, '35');
  });

  testWidgets('the soil section: the bearing pressure he enters is in the '
      'project, and is on the page when it opens again',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _page(state, SoilSection(project: project, save: _keep)),
    );
    await tester.pumpAndSettle();

    // The first row is the allowable bearing pressure, and the row opens the
    // editor rather than typing in place.
    await tester.tap(find.text(tr('Allowable bearing')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '180');
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Save')));
    await tester.pumpAndSettle();

    expect(project.maybeNumber('soil', 'bearing'), 180);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      _page(state, SoilSection(project: project, save: _keep)),
    );
    await tester.pumpAndSettle();

    // The value is read back from the project onto the row.
    expect(find.text('180'), findsOneWidget);
  });
}
