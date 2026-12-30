// The mode the columns page opens on is the project's answer.
//
// A reader who chooses "I have a section" and comes back used to find the page
// on the engine's mode again: the choice lived in the page's own state, so it
// was gone the moment the page was. A page that forgets what it was told is a
// page the reader has to set up twice.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project() => Project(
  name: 'cols',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
      'columnBraceX': 1,
      'columnBraceY': 1,
      'braceConditions': true,
    },
    'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
  },
);

Widget _host(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: const Scaffold(body: ColumnsScreen()),
  ),
);

void main() {
  testWidgets('the mode the reader chose is written into the project', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_host(state));
    await tester.pump(const Duration(milliseconds: 200));

    // The page opens on the engine's mode.
    expect(state.project!.maybeNumber('columns', 'mode'), isNull);

    await tester.tap(find.text('I have a section'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      state.project!.maybeNumber('columns', 'mode'),
      1,
      reason: 'the reader chose the section mode and the project does not hold it',
    );

    // Opened again, the page comes back on the mode he left it in.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_host(state));
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      state.project!.maybeNumber('columns', 'mode'),
      1,
      reason: 'the choice survived the page, which is the point',
    );
  });
}
