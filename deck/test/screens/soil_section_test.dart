// The soil card and its editor. Four things are held here: the card prints the
// workbook cell beside every value; a missing value never prints a zero; a
// missing value the design needs says it was never entered and the card says
// what stops, instead of a dash that reads like an answer; and the number is
// changed on its own screen and lands in the project.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/inputs/soil_section.dart';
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

Project _project(Map<String, Map<String, dynamic>> modules) =>
    Project(name: 'اختبار', modules: modules);

void main() {
  // The card is asserted in the language the user reads. Without this the
  // dictionary answers in English and every Arabic assertion fails against a
  // screen that is correct.
  setUpAll(() => useLanguageForSession('ar'));

  testWidgets('a missing required value says so, and the card says what stops', (WidgetTester tester) async {
    await tester.pumpWidget(_host(SoilSection(project: _project(<String, Map<String, dynamic>>{}))));
    await tester.pump();
    for (final String cell in <String>['Inputs!C90', 'Inputs!C91', 'Inputs!C92']) {
      expect(find.text(cell), findsOneWidget, reason: cell);
    }
    // One word for a value that is not there: «ناقص», the same word the
    // refusal lists use. It read «غير مدخل» here and «مش مكتوب» on the cover
    // card, and the reader had three words for one state.
    expect(find.text('ناقص'), findsNWidgets(3));
    expect(find.text('—'), findsNothing);
    expect(find.text('0'), findsNothing);
    expect(find.textContaining('تصميم القواعد لا يتم'), findsOneWidget);
  });

  testWidgets('a held value is printed, and nothing says it is missing', (WidgetTester tester) async {
    await tester.pumpWidget(_host(SoilSection(
      project: _project(<String, Map<String, dynamic>>{
        'soil': <String, dynamic>{'bearing': 250.0, 'foundingDepth': 1.5, 'unitWeight': 18.0},
      }),
    )));
    await tester.pump();
    expect(find.text('250'), findsOneWidget);
    expect(find.text('1.5'), findsOneWidget);
    expect(find.text('18'), findsOneWidget);
    expect(find.text('ناقص'), findsNothing);
    expect(find.textContaining('تصميم القواعد لا يتم'), findsNothing);
  });

  testWidgets('editing one field writes that field and nothing else', (WidgetTester tester) async {
    final Project p = _project(<String, Map<String, dynamic>>{
      'soil': <String, dynamic>{'bearing': 250.0},
    });
    Project? saved;
    await tester.pumpWidget(_host(SoilSection(
      project: p,
      save: (Project q) async {
        saved = q;
        return SaveResult.saved(DateTime(2026, 12, 27));
      },
    )));
    await tester.pump();

    await tester.tap(find.textContaining('Inputs!C90'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Inputs!C90'), findsWidgets);

    await tester.enterText(find.byType(TextField), '300');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.modules['soil']!['bearing'], 300.0);
    expect(saved!.modules['soil']!.containsKey('foundingDepth'), isFalse);
  });
}
