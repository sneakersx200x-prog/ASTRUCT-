// The soil numbers are the project's, not the screen's.
//
// They used to live in the screen's own controllers and nowhere else: the
// engineer typed the allowable bearing pressure and the founding depth, closed
// the page, and the two numbers were gone - and the 3D had nothing to size a pad
// on. This test types all six, reads the project, then builds the page again
// from nothing and expects the numbers to be on it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project() => Project(
  name: 'F',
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

void main() {
  const Map<String, String> typed = <String, String>{
    'qAllow': '200',
    'foundingDepth': '1.5',
    'cover': '50',
    'fcu': '35',
    'fy': '420',
    'serviceRatio': '1.4',
  };

  testWidgets('the six numbers are written to the project as they are typed, '
      'and are on the page when it is opened again', (WidgetTester tester) async {
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    Widget page() => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: const Scaffold(body: FootingsScreen()),
      ),
    );

    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    for (final MapEntry<String, String> e in typed.entries) {
      await tester.enterText(find.byKey(ValueKey<String>(e.key)), e.value);
      await tester.pumpAndSettle();
    }

    // The project holds them, so anything that reads the project sees them.
    for (final MapEntry<String, String> e in typed.entries) {
      expect(
        state.project!.maybeNumber('footings', e.key),
        double.parse(e.value),
        reason: '${e.key} did not reach the project',
      );
    }

    // Closed and opened again: the page is built from nothing, and the numbers
    // are still on it. A controller alone would come back empty here.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    for (final MapEntry<String, String> e in typed.entries) {
      final TextField f =
          tester.widget<TextField>(find.byKey(ValueKey<String>(e.key)));
      expect(f.controller!.text, e.value, reason: '${e.key} did not come back');
    }
  });

  testWidgets('an emptied field is cleared from the project, not left on the '
      'old number and not read as zero', (WidgetTester tester) async {
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          home: const Scaffold(body: FootingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey<String>('qAllow')), '200');
    await tester.pumpAndSettle();
    expect(state.project!.maybeNumber('footings', 'qAllow'), 200);

    await tester.enterText(find.byKey(const ValueKey<String>('qAllow')), '');
    await tester.pumpAndSettle();
    expect(state.project!.maybeNumber('footings', 'qAllow'), isNull);
    expect(state.project!.has('footings', 'qAllow'), isFalse);
  });
}
