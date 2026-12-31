// A page opened before the project exists has to load when the project arrives.
//
// The gate used to be a bool: `if (_loaded) return; _loaded = true;` and only
// then `if (p == null) return;`. The flag closed before the project was
// checked, so the page never loaded again - not when the project arrived and
// not when it was replaced - and three of these pages opened on the app's own
// numbers: columns on 300x300, the tank on 1000x850, the flat slab on 6.0x5.0.
//
// The guard in test/guards says the bool is gone. This one says the behaviour
// it replaced is there: the page fills when the project arrives.
//
//   flutter test test/screens/load_gate_waits_for_the_project_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/tank_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _page(AppState s) => AppScope(
      state: s,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
        home: const Scaffold(body: TankScreen()),
      ),
    );

String _field(WidgetTester t, String label) {
  for (final Element e in find.byType(EditableText).evaluate()) {
    final EditableText w = e.widget as EditableText;
    String found = '';
    e.visitAncestorElements((Element a) {
      if (a.widget is InputDecorator) {
        found = (a.widget as InputDecorator).decoration.labelText ?? '';
        return false;
      }
      return true;
    });
    if (found.startsWith(label)) return w.controller.text;
  }
  return '<no field labelled $label>';
}

void main() {
  testWidgets('a page opened with no project fills when one arrives',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 2000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);

    final AppState s = AppState(isAr: false, webFonts: false);
    addTearDown(s.dispose);

    // No project at all: the state the flag used to close on.
    await t.pumpWidget(_page(s));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    t.takeException();

    // Now a project with numbers that are not the page's own defaults: 377 is
    // nowhere in the app, and 300 - the page's own initial value - is.
    // The tank page opens on its own suggestions - 1000 x 850, fcu 35 - and
    // these are not them.
    final Project p = Project(name: 'late');
    p.setValue('tank', 'b', 700.0);
    p.setValue('tank', 'fcu', 30.0);
    s.openProject(p);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    t.takeException();

    expect(_field(t, 'Strip width'), '700',
        reason: 'the width is the project\'s, not the 1000 the page opened on');
    expect(_field(t, 'fcu (MPa)'), '30',
        reason: 'the grade is the project\'s, not the 35 the page opened on');
  });
}
