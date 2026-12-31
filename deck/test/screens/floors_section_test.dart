// المناسيب card. Three things are held here: nothing entered says so instead of
// printing a height, the storeys above the ground print as groups with their
// counts when they disagree, and an edit writes the list and nothing else.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/inputs/floors_section.dart';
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
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

Project _p(List<double>? heights) => Project(
      name: 'اختبار',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'floors': 5,
          if (heights != null) 'storeyHeights': heights,
        },
      },
    );

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  testWidgets('no heights entered: the card says so and prints no height', (WidgetTester tester) async {
    await tester.pumpWidget(_host(FloorsSection(project: _p(null))));
    await tester.pump();
    expect(find.textContaining('مناسيب الأدوار مش مدخلة'), findsOneWidget);
    // Two empty rows, one word: a height nobody entered is a missing input,
    // and the dash said nothing about which of the two it was.
    expect(find.text('مش محدد'), findsNWidgets(2));
    expect(find.text('—'), findsNothing);
    expect(find.text('3.1'), findsNothing);
    expect(find.text('3.00'), findsNothing);
  });

  testWidgets('one storey: the typical row says there is none', (WidgetTester tester) async {
    await tester.pumpWidget(_host(FloorsSection(project: _p(<double>[3.2]))));
    await tester.pump();
    // The ground height is in, so the card is not "not entered": it says the
    // typical storey does not exist, which is a fact about the building.
    expect(find.textContaining('مناسيب الأدوار مش مدخلة'), findsNothing);
    expect(find.textContaining('مفيش دور متكرر'), findsOneWidget);
    expect(find.text('مش موجود'), findsOneWidget);
    expect(find.text('3.20'), findsOneWidget);
  });

  testWidgets('equal storeys print one typical height', (WidgetTester tester) async {
    await tester.pumpWidget(_host(FloorsSection(
      project: _p(<double>[3.5, 3.0, 3.0, 3.0, 3.0]),
    )));
    await tester.pump();
    expect(find.text('3.50'), findsOneWidget);
    expect(find.text('3.00'), findsOneWidget);
    expect(find.textContaining('×'), findsNothing);
  });

  testWidgets('storeys that differ print as groups with their counts', (WidgetTester tester) async {
    await tester.pumpWidget(_host(FloorsSection(
      project: _p(<double>[3.5, 3.0, 3.0, 3.2, 3.0]),
    )));
    await tester.pump();
    expect(find.text('3.50'), findsOneWidget);
    // three storeys at 3.00 and one at 3.20; most common first
    // the string is isolated with LRI/PDI so the Arabic paragraph does not
    // reorder its groups
    expect(find.text('\u20663.00 × 3 · 3.20 × 1\u2069'), findsOneWidget);
  });

  testWidgets('editing the typical height writes every storey above the ground', (WidgetTester tester) async {
    final Project p = _p(<double>[3.5, 3.0, 3.0, 3.0, 3.0]);
    Project? saved;
    await tester.pumpWidget(_host(FloorsSection(
      project: p,
      save: (Project q) async {
        saved = q;
        return SaveResult.saved(DateTime(2026, 12, 27));
      },
    )));
    await tester.pump();
    await tester.tap(find.textContaining('Inputs!C24'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '3.2');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    expect(saved!.modules['model']!['storeyHeights'], <double>[3.5, 3.2, 3.2, 3.2, 3.2]);
  });
}
