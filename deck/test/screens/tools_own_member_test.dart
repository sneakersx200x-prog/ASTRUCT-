// The member the engineer enters: the numbers on the page are the kernel's, and
// the two states that are not numbers are answered in words.
//
// What this measures: the rows the page prints for a simply supported beam and
// for a propped cantilever, held against the closed forms wL^2/8, 5wL/8, 3wL/8
// and 5wL^4/(384EI) worked out here and not read from the page; that a model
// with no load prints no table at all; and that a model with no support is
// refused as a mechanism with the count beside it.
// What it does not measure: whether the page reads well at 360 - that is the
// picture in tools_shot_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/tools/tools_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _app({bool ar = false}) {
  final AppState s = AppState(webFonts: false, isAr: ar);
  addTearDown(s.dispose);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: ar, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: const Scaffold(body: ToolsScreen()),
    ),
  );
}

Future<void> _pump(WidgetTester tester, {bool ar = false}) async {
  useLanguageForSession(ar ? 'ar' : 'en');
  addTearDown(clearLanguageOverride);
  await tester.binding.setSurfaceSize(const Size(360, 4000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(_app(ar: ar));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String field, String text) async {
  await tester.enterText(find.byKey(ValueKey<String>('own-member-$field')), text);
  await tester.pumpAndSettle();
}

Future<void> _pick(WidgetTester tester, String label) async {
  // The first chip carrying a label is the support at A, the second at B.
  await tester.tap(find.widgetWithText(ChoiceChip, label).first);
  await tester.pumpAndSettle();
}

/// The value printed on the row named [name], as the page prints it.
String _valueOf(WidgetTester tester, String name) {
  final Finder row = find.ancestor(
    of: find.text(ltrIsolate(name)),
    matching: find.byType(Row),
  );
  final Finder texts = find.descendant(of: row.first, matching: find.byType(Text));
  final List<String> all = <String>[
    for (final Element e in texts.evaluate()) (e.widget as Text).data ?? '',
  ];
  // The row is the name and the value, and the value is the last thing in it.
  return all.last;
}

void main() {
  testWidgets('a simply supported beam prints wL/2, wL^2/8 and 5wL^4/384EI',
      (WidgetTester tester) async {
    await _pump(tester);
    // 6 m, 250 x 600, E = 30000 MPa, q = 10 kN/m.
    // I = 0.25 * 0.6^3 / 12 = 0.0045 m^4, EI = 135000 kN.m^2.
    expect(_valueOf(tester, 'R_A_y'), ltrIsolate('30 kN'));
    expect(_valueOf(tester, 'R_B_y'), ltrIsolate('30 kN'));
    expect(_valueOf(tester, 'M_max'), ltrIsolate('45 kN·m'));
    expect(_valueOf(tester, 'x_of_M_max'), ltrIsolate('3 m'));
    // 5 * 10 * 6^4 / (384 * 135000) = 0.00125 m
    // Downward is negative in the kernel's own reading of the deflection.
    expect(_valueOf(tester, 'v_max'), ltrIsolate('-1.25 mm'));
    expect(_valueOf(tester, 'M_left_of_x_3'), ltrIsolate('45 kN·m'));
    expect(_valueOf(tester, 'M_A_internal'), ltrIsolate('0 kN·m'));
  });

  testWidgets('a propped cantilever prints 5wL/8, 3wL/8 and -wL^2/8',
      (WidgetTester tester) async {
    await _pump(tester);
    // The first 'Fixed' chip is the support at A, the second is the support at B.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Fixed').first);
    await tester.pumpAndSettle();
    expect(_valueOf(tester, 'R_A_y'), ltrIsolate('37.5 kN'));
    expect(_valueOf(tester, 'R_B_y'), ltrIsolate('22.5 kN'));
    expect(_valueOf(tester, 'M_A_internal'), ltrIsolate('-45 kN·m'));
    expect(_valueOf(tester, 'M_A_reaction'), ltrIsolate('45 kN·m'));
  });

  testWidgets('a point load at midspan prints PL/4 and PL/2', (WidgetTester tester) async {
    await _pump(tester);
    await _type(tester, 'q', '');
    await _type(tester, 'p', '20');
    await _type(tester, 'pa', '3');
    expect(_valueOf(tester, 'R_A_y'), ltrIsolate('10 kN'));
    expect(_valueOf(tester, 'M_max'), ltrIsolate('30 kN·m'));
    // The shear jumps across the load, and both faces are printed.
    expect(_valueOf(tester, 'V_left_of_x_3'), ltrIsolate('10 kN'));
    expect(_valueOf(tester, 'V_right_of_x_3'), ltrIsolate('-10 kN'));
  });

  testWidgets('a model with no load prints no table, and keeps the geometry',
      (WidgetTester tester) async {
    await _pump(tester);
    await _type(tester, 'q', '');
    expect(find.text(ltrIsolate('R_A_y')), findsNothing);
    expect(find.text(ltrIsolate('M_max')), findsNothing);
    expect(find.text('No load on the model, so there is nothing to analyse'),
        findsOneWidget);
    // The inputs are still on the page: the geometry is the part that exists.
    expect(find.byKey(const ValueKey<String>('own-member-span')), findsOneWidget);
  });

  testWidgets('roller on both ends is refused as a mechanism, with the count',
      (WidgetTester tester) async {
    await _pump(tester);
    await _pick(tester, 'Roller'); // the first roller chip is support A
    expect(find.text('Not enough support: the model is a mechanism'), findsOneWidget);
    // 3m + r - 3j = 3 + 2 - 6, the plane frame's own count.
    expect(find.text(ltrIsolate('3m + r - 3j = 3 + 2 - 6 = -1')), findsOneWidget);
    expect(find.text(ltrIsolate('R_A_y')), findsNothing);
  });

  testWidgets('a mechanism with no load is a beam with no load, not a mechanism',
      (WidgetTester tester) async {
    await _pump(tester);
    await _pick(tester, 'Roller'); // both ends on rollers
    await _type(tester, 'q', '');
    expect(find.text('No load on the model, so there is nothing to analyse'),
        findsOneWidget);
    expect(find.text('Not enough support: the model is a mechanism'), findsNothing);
  });

  testWidgets('Arabic-Indic digits are read as numbers', (WidgetTester tester) async {
    await _pump(tester, ar: true);
    await _type(tester, 'q', '١٠');
    expect(_valueOf(tester, 'R_A_y'), ltrIsolate('30 kN'));
  });

  testWidgets('the page is Arabic in Arabic, symbols and all', (WidgetTester tester) async {
    await _pump(tester, ar: true);
    expect(find.text('عضو من عندك'), findsOneWidget);
    expect(find.text('الجواب'), findsOneWidget);
    // The row names stay Latin and isolated: they are the kernel's readings.
    expect(find.text(ltrIsolate('M_A_internal')), findsOneWidget);
    expect(find.text(ltrIsolate('45 kN·m')), findsWidgets);
  });
}
