// A clause reference is read in one direction, wherever it is printed.
//
// `6-8-3-3-1 (ب)` is a Latin reference followed by an Arabic letter, and in a
// right-to-left paragraph it printed as `(ب) 1-3-3-8-6`; the walls guide's
// notes carry the clause and the page inside an Arabic sentence and printed
// both reversed. The engineer then looks up a clause that is not the one the
// number came from. The fix is at the render, not in the two hundred strings:
// these tests read what the widgets actually hold.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/inputs/walls_section.dart';
import 'package:astruct/screens/walls_clause_guide_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');
final RegExp _reference = RegExp(r'(p\.\s?\d|Eq\s*\[?6-|6-\d+-\d+|cl\.?\s?6-)');
const String _lri = '\u2066';

/// Every rendered line that carries both Arabic and a clause reference, and
/// whether each one is isolated.
List<(String, bool)> _lines(WidgetTester tester) => <(String, bool)>[
  for (final Element e in find.byType(Text).evaluate())
    if ((e.widget as Text).data case final String d
        when _arabic.hasMatch(d) && _reference.hasMatch(d))
      (d, d.contains(_lri)),
];

void main() {
  testWidgets('the walls guide prints its references isolated', (
    WidgetTester tester,
  ) async {
    // The language is the app's, not the test's: ltrRefs reads it.
    final AppState state = AppState(isAr: true, themeMode: ThemeMode.dark);
    addTearDown(state.dispose);
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        home: const Scaffold(body: WallsClauseGuideScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final List<(String, bool)> lines = _lines(tester);
    expect(
      lines,
      isNotEmpty,
      reason: 'the guide must print at least one Arabic line with a reference',
    );
    for (final (String line, bool isolated) in lines) {
      expect(isolated, isTrue, reason: 'not isolated: $line');
    }
  });

  testWidgets('the wall inputs print their clause isolated', (
    WidgetTester tester,
  ) async {
    final AppState state = AppState(isAr: true, themeMode: ThemeMode.dark);
    addTearDown(state.dispose);
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          home: Scaffold(
            body: WallsSection(project: Project(name: 'حائط')),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final List<(String, bool)> lines = _lines(tester);
    expect(
      lines,
      isNotEmpty,
      reason: 'the wall card prints the clause beside each number',
    );
    for (final (String line, bool isolated) in lines) {
      expect(isolated, isTrue, reason: 'not isolated: $line');
    }
  });
}
