// The cover card says it has no section, and offers the control that sets one.
//
// With no exposure section the card used to print each member's cover as the
// typed number raised to nothing - a cover table 4-13 allows for section 1 at
// f_cu > 25 and for nothing else. The rows are dashes now, and the card says
// what is missing and gives the reader the list that answers it.
import 'package:flutter/material.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project({String? section}) => Project(
  name: 'P',
  modules: <String, Map<String, dynamic>>{
    'cover': <String, dynamic>{
      'slab': 25.0,
      'beam': 25.0,
      'column': 25.0,
      'footing': 75.0,
      if (section != null) 'crackSection': section,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0, 'barDia': 12.0},
  },
);

Widget _page(AppState s) => AppScope(
  state: s,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
    home: const Scaffold(body: InputsScreen()),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  testWidgets('no section: the card says so and offers the list',
      (WidgetTester tester) async {
    final AppState s = AppState(isAr: false, webFonts: false);
    addTearDown(s.dispose);
    s.openProject(_project());
    await tester.pumpWidget(_page(s));
    await _settle(tester);

    expect(
      find.textContaining(tr('no exposure section is defined: the cover is read from table 4-13 through it, and the app does not choose one')),
      findsWidgets,
      reason: 'the card printed covers with no section behind them',
    );
    expect(find.text(tr('Choose the section')), findsWidgets);
  });

  testWidgets('a section set: no complaint', (WidgetTester tester) async {
    final AppState s = AppState(isAr: false, webFonts: false);
    addTearDown(s.dispose);
    s.openProject(_project(section: 'third'));
    await tester.pumpWidget(_page(s));
    await _settle(tester);

    expect(find.textContaining(tr('no exposure section is defined: the cover is read from table 4-13 through it, and the app does not choose one')), findsNothing);
  });
}
