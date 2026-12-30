// Every screen, opened while the design is still being computed off the main
// isolate. A screen that assumes the reading is there throws here, by name.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/theme/app_theme.dart';

List<String> _ids() {
  final Set<String> ids = <String>{};
  for (final NavGroup g in Nav.groups) {
    for (final NavItem i in g.items) {
      ids.add(i.id);
    }
  }
  return ids.toList()..sort();
}

void main() {
  testWidgets('every screen opens while the design is computing', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final AppState s = AppState(webFonts: false, isAr: true, computeOffMain: true)
      ..openProject(referenceProject(name: 'reference'))
      ..navId = 'dashboard';
    addTearDown(s.dispose);
    await tester.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const AppShell(),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    // A fresh project right before the walk: its design is in flight, so every
    // screen below is opened in the computing state, not after it.
    s.openProject(referenceProject(name: 'in-flight')..setValue('model', 'floors', 9));
    final List<String> broken = <String>[];
    int sawComputing = 0;
    for (final String id in _ids()) {
      s.setNav(id);
      await tester.pump();
      if (s.computing) sawComputing++;
      final Object? e = tester.takeException();
      if (e != null) broken.add('$id: $e');
    }
    // ignore: avoid_print
    print('GUARD routes=${_ids().length} sawComputing=$sawComputing broken=${broken.length}');
    for (final String b in broken) {
      // ignore: avoid_print
      print('BROKEN $b');
    }
    expect(broken, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
