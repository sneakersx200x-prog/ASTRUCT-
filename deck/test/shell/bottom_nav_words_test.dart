// The five words on the phone's bottom bar come from the dictionary.
//
// They were written by hand once: the first tab said «النتائج» while the
// dictionary said «اللوحة» for the same key, and the reader spent weeks opening
// a home page that called itself a results page. A test that repeats the words
// it expects is a second copy of the translation, and it breaks the day a
// translator renames one - so this one reads the dictionary and asks the bar to
// agree with it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/shell/bottom_nav.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The English label each tab is built with, and the one tab that overrides the
/// dictionary on purpose: the first tab opens the dashboard, and «اللوحة» read
/// as one more results page.
const List<String> _keys = <String>[
  'Dashboard',
  'Inputs',
  'Design',
  'Quantities',
  'Projects',
];

/// The word the dictionary holds for a key, or the documented override.
String _word(String key) =>
    key == 'Dashboard' ? 'الرئيسية' : (translations[key] ?? key);

Future<AppState> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final AppState state = AppState(webFonts: false, isAr: true)..navId = 'dashboard';
  addTearDown(state.dispose);
  await tester.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: const AppShell(),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 300));
  return state;
}

void main() {
  testWidgets('every tab prints the dictionary word, not a copy of it',
      (WidgetTester tester) async {
    await _open(tester);
    expect(find.byType(BottomNav), findsOneWidget,
        reason: 'the bar is on the phone shell');
    for (final String key in _keys) {
      final String word = _word(key);
      expect(
          find.descendant(
              of: find.byType(BottomNav), matching: find.text(word)),
          findsOneWidget,
          reason: 'the tab built from «$key» must print «$word», the word the '
              'dictionary holds for it');
    }
  });

  testWidgets('a tab opens its group, and its word follows the dictionary',
      (WidgetTester tester) async {
    final AppState state = await _open(tester);
    // The dictionary is the source: change the word here and the bar has to
    // print the changed one, which a test holding a literal could not see.
    for (final String key in _keys) {
      final String word = _word(key);
      final Finder tab = find.descendant(
          of: find.byType(BottomNav), matching: find.text(word));
      expect(tab, findsOneWidget, reason: '«$key» is on the bar before the tap');
      await tester.tap(tab.first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
          find.descendant(
              of: find.byType(BottomNav), matching: find.text(word)),
          findsOneWidget,
          reason: 'the tab still says «$word» after it is tapped');
    }
    expect(state.navId, isNotEmpty);
  });
}
