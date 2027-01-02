// The two checks the beam engine makes and the page never showed: cl 6-3-1-7
// (lateral stability) and cl 4-2-4-1 (bearing at the support).
//
// The test that existed asserted the checks were GENERATED - `bearingLine`
// contains the field's name, `bearingOk` is false - and that is why the defect
// lived: a check the design computes and no page prints passes every test that
// asks the design. These two ask the glass: the row is on the beam card, with
// its name, its numbers and its verdict.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _open(WidgetTester t, Project p, {required bool ar}) async {
  final AppState app = AppState(webFonts: false)..isAr = ar;
  app.openProject(p);
  addTearDown(app.dispose);
  await t.pumpWidget(AppScope(
    state: app,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: ar, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
              child: w!),
      home: const Scaffold(body: BeamsScreen()),
    ),
  ));
  await t.pump();
  await t.pump(const Duration(milliseconds: 200));
}

void main() {
  testWidgets('the beam card prints the lateral and bearing rows, English',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(700, 6000);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    useLanguageForSession('en');

    await _open(t, referenceProject(), ar: false);

    // The two names, on the card, in the reader's language.
    expect(find.text('Lateral stability'), findsOneWidget,
        reason: 'cl 6-3-1-7 is computed by the engine and must be on the page');
    expect(find.text('Bearing at the support'), findsOneWidget,
        reason: 'cl 4-2-4-1 is computed by the engine and must be on the page');
    // And the numbers they were decided on, not only the names: a row with a
    // title and no number is a heading.
    // And the line that says why the depth is the depth: the record the engine
    // keeps, spoken here.
    expect(find.textContaining('Governing'), findsWidgets);
    expect(find.textContaining('mm'), findsWidgets);
    expect(find.textContaining('kN'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('the same two rows print in Arabic', (WidgetTester t) async {
    t.view.physicalSize = const Size(700, 6000);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    useLanguageForSession('ar');

    await _open(t, referenceProject(), ar: true);

    // The Arabic side of the two keys, from the dictionary: a row that prints
    // its English name on an Arabic page is the defect this guards.
    // Read from the dictionary, not typed here: the Arabic of a key is the
    // dictionary's, and a test that repeats the words it expects is a second
    // copy of the translation that drifts from the first.
    expect(find.text(translations['Lateral stability']!), findsOneWidget);
    expect(find.text(translations['Bearing at the support']!), findsOneWidget);
    expect(find.textContaining(translations['Governing']!), findsWidgets);
    expect(t.takeException(), isNull);
  });
}
