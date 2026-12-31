// The "default" mark belongs to the number, not to the field.
//
// `Concrete fcu` opens on the engine's 30 and says `default`; the moment the
// engineer types 35 the field holds his number, and a mark that stays says the
// app chose it. A reader takes a marked value as the app's, which is the
// opposite of what the mark is for.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _open(WidgetTester t, Project p) async {
  useLanguageForSession('en');
  final AppState state = AppState(webFonts: false)..openProject(p);
  addTearDown(state.dispose);
  await t.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: const Scaffold(body: FootingsScreen()),
    ),
  ));
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('the mark goes when the engineer types his own number',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(420, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await _open(t, referenceProject());
    final int before = find.text('default').evaluate().length;
    expect(before, greaterThan(0), reason: 'no field is marked at all');

    await t.enterText(find.byKey(const ValueKey<String>('fcu')), '35');
    await t.pump(const Duration(milliseconds: 400));
    final int after = find.text('default').evaluate().length;
    expect(after, before - 1,
        reason: 'fcu holds 35 now and the page still calls it the default');
  });
}
