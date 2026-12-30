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
import 'package:astruct/engine/input/project/soil_inputs.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _project() => Project(
  name: 'F',
  modules: <String, Map<String, dynamic>>{
    'soil': <String, dynamic>{'bearing': 200},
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
  // The bearing capacity is not in this map any more: it is the soil card's
  // number (Inputs!C90) and this page reads it. The fixture holds it there.
  const Map<String, String> typed = <String, String>{
    'foundingDepth': '1.5',
    'cover': '50',
    'fcu': '35',
    'fy': '420',
    'serviceRatio': '1.4',
  };

  testWidgets('the numbers this card owns are written to the project as they '
      'are typed, and are on the page when it is opened again',
      (WidgetTester tester) async {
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
    //
    // All but one live under `footings`. The founding depth does not: the soil
    // card is its one home (`soil/foundingDepth`), and this page shows it and
    // types into it, because a copy here and a copy there is how the number the
    // engineer saw reached nothing. This test asserted the copy.
    for (final MapEntry<String, String> e in typed.entries) {
      final String module = e.key == kSoilFoundingDepthKey ? kSoilModule : 'footings';
      expect(
        state.project!.numberAt(StorageKey.of(module, e.key)!),
        double.parse(e.value),
        reason: '${e.key} did not reach $module',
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

    // A field this page owns: typed, and the project holds it.
    await tester.enterText(find.byKey(const ValueKey<String>('cover')), '75');
    await tester.pumpAndSettle();
    expect(state.project!.numberAt(StorageKey.footingsCover), 75);

    // Emptied: the key goes, and nothing reads the old number as a zero.
    await tester.enterText(find.byKey(const ValueKey<String>('cover')), '');
    await tester.pumpAndSettle();
    expect(state.project!.numberAt(StorageKey.footingsCover), isNull);
    expect(state.project!.holds(StorageKey.footingsCover), isFalse);

    // The bearing capacity is not typed here at all: it is the soil card's.
    expect(find.byKey(const ValueKey<String>('qAllow')), findsNothing);
  });
}
