// The slab screen, held to one thing above all: it is wired to the engine. A
// field that changes has to change a number on the screen. A screen that opens
// and shows rows it did not compute is the defect this test exists to catch.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: child),
    ),
  );
}

Project _p({double? thickness = 140, bool full = true}) => Project(
      name: 'اختبار',
      modules: <String, Map<String, dynamic>>{
        'slab': <String, dynamic>{
          if (full) ...<String, dynamic>{
            'fcu': 30.0,
            'fy': 400.0,
            'cover': 20.0,
            'barDia': 10.0,
          },
          if (thickness != null) 'thickness': thickness,
        },
      },
    );

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  testWidgets('changing a field changes a number on the screen', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 2000));
    final SlabInputs thin = SlabInputs(fcu: 30, fy: 400, cover: 20, barDiameter: 10, thickness: 140);
    final SlabInputs thick = SlabInputs(fcu: 30, fy: 400, cover: 20, barDiameter: 10, thickness: 200);
    final String before = thin.results.firstWhere((Computed r) => r.label.toLowerCase().contains('depth')).value;
    final String after = thick.results.firstWhere((Computed r) => r.label.toLowerCase().contains('depth')).value;
    expect(before, isNot(after), reason: 'the engine itself must answer differently');

    await tester.pumpWidget(_host(SlabScreen(
      project: _p(),
      save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 27)),
    )));
    await tester.pump();
    expect(find.textContaining(before), findsWidgets);

    await tester.enterText(find.byKey(const ValueKey<String>('thickness')), '200');
    await tester.pump();
    expect(find.textContaining(after), findsWidgets);
    expect(find.textContaining(before), findsNothing);
  });

  testWidgets('a missing input is named, and nothing is computed', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 2000));
    await tester.pumpWidget(_host(SlabScreen(project: _p(thickness: null))));
    await tester.pump();
    expect(find.textContaining('مش محسوب'), findsWidgets);
    // the dictionary isolates the Latin unit reference (FSI/PDI), so the row is
    // asserted on the Arabic word rather than on 'السماكة t'
    expect(find.textContaining('السماكة'), findsWidgets);
    expect(find.textContaining('ناقص'), findsOneWidget);
    expect(find.text('0 mm'), findsNothing);
  });

  // The two declarations the waiver of 4-3-2 rests on: the screen asks, and a
  // blank field is "not stated" - not a default, and not a silent yes.
  testWidgets('the declaration rows say not stated until the engineer answers',
      (WidgetTester tester) async {
    await tester.pumpWidget(_host(SlabScreen(project: _p(), save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 29)))));
    await tester.pumpAndSettle();
    expect(find.textContaining('not stated'), findsWidgets,
        reason: 'a blank field must read not stated, not declared');
  });
}
