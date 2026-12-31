// The two controls the card's doors land on: the bracing tick and the cover
// field. Without them the doors opened onto cards that could not answer.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project() => Project(
  name: 'P',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6],
      'floors': 3,
      'storeyHeights': <double>[3, 3, 3],
      'columnSideM': 0.4,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0, 'barDia': 12.0},
    'cover': <String, dynamic>{'crackSection': 'second'},
  },
);

Widget _page(AppState s, Widget child) => AppScope(
  state: s,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
    home: Scaffold(body: child),
  ),
);

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 200));
  await t.pump(const Duration(milliseconds: 200));
}

void main() {
  testWidgets('the cover card holds the cover the column is designed at',
      (WidgetTester t) async {
    final AppState s = AppState(isAr: false, webFonts: false);
    addTearDown(s.dispose);
    final Project p = _project();
    s.openProject(p);
    await t.pumpWidget(_page(s, const InputsScreen()));
    await _settle(t);

    expect(p.maybeNumber('cover', 'column'), isNull);
    await t.enterText(
        find.byKey(const ValueKey<String>('cover-column')), '40');
    await _settle(t);
    expect(p.maybeNumber('cover', 'column'), 40,
        reason: 'the cover field writes a key the design does not read');
  });
}
