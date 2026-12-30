// The slab screen, held to one thing above all: it is wired to the engine. A
// field that changes has to change a number on the screen. A screen that opens
// and shows rows it did not compute is the defect this test exists to catch.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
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
            'barDia': 10.0,
          },
          if (thickness != null) 'thickness': thickness,
        },
        // The cover is the cover rule's, not the slab module's: one key, and
        // the page reads it from `cover/slab`. A fixture that typed it under
        // `slab` was designing on a cover the page never saw.
        if (full) 'cover': <String, dynamic>{'slab': 20.0},
      },
    );


/// Every string the screen prints. A finder built from a variable is invisible
/// to the l10n guard that counts them, so the assertions read the widgets
/// instead - and reading them is the stronger check anyway: it says what the
/// screen printed, not that something somewhere matched.
List<String> _printed(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((Text w) => w.data ?? w.textSpan?.toPlainText() ?? '')
    .toList();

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
    // The page is a ListView, so a row below the fold is not built at all: a
    // test that reads the printed strings without scrolling is testing the top
    // of the page and calling the rest missing. Scroll the row the test is
    // about into view, then read.
    await tester.scrollUntilVisible(find.textContaining(before), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pump();
    expect(_printed(tester).any((String s) => s.contains(before)), isTrue,
        reason: 'the screen prints $before');

    await tester.enterText(find.byKey(const ValueKey<String>('thickness')), '200');
    await tester.pump();
    await tester.scrollUntilVisible(find.textContaining(after), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pump();
    expect(_printed(tester).any((String s) => s.contains(after)), isTrue,
        reason: 'the screen prints $after');
    expect(_printed(tester).any((String s) => s.contains(before)), isFalse,
        reason: 'the old number is gone');
  });

  testWidgets('the sustained share of the live load is a field, and blank is '
      'not zero', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 2400));
    final Project project = _p();
    await tester.pumpWidget(_host(SlabScreen(
      project: project,
      save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 29)),
    )));
    await tester.pump();

    // The row is on the page, in Arabic, and the field it writes is the project
    // key the slab reader reads - one key, not a second spelling.
    expect(find.text(tr('Sustained part of the live load')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('sustainedLiveFraction')),
        findsOneWidget);

    // Blank: the project holds no such key at all. A zero here would say the
    // whole live load is transient, which is a statement about the floor that
    // nobody made.
    expect(project.modules['slab']?.containsKey('sustainedLiveFraction'), isFalse,
        reason: 'an empty field is an answer he has not given, not a zero');

    await tester.enterText(
        find.byKey(const ValueKey<String>('sustainedLiveFraction')), '0.6');
    await tester.pump();
    expect(project.modules['slab']?['sustainedLiveFraction'], 0.6,
        reason: 'the number is saved on the key the project layer reads');

    // And clearing it puts the project back to unanswered rather than to zero.
    await tester.enterText(
        find.byKey(const ValueKey<String>('sustainedLiveFraction')), '');
    await tester.pump();
    expect(project.modules['slab']?.containsKey('sustainedLiveFraction'), isFalse);
  });

  testWidgets('a missing input is named, and nothing is computed', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 2000));
    await tester.pumpWidget(_host(SlabScreen(project: _p(thickness: null))));
    await tester.pump();
    // Same list, same rule: the row that says "not computed" is below the
    // fold and a lazy list has not built it, so the page is scrolled until it
    // is - rather than read from the top and called missing.
    for (int i = 0;
        i < 12 && find.textContaining('مش محسوب').evaluate().isEmpty;
        i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pump();
    }
    expect(find.textContaining('مش محسوب'), findsWidgets);
    // the dictionary isolates the Latin unit reference (FSI/PDI), so the row is
    // asserted on the Arabic word rather than on 'السماكة t'
    expect(find.textContaining('السماكة'), findsWidgets);
    expect(find.textContaining('ناقص'), findsOneWidget);
    expect(find.text('0 mm'), findsNothing);
  });
}
