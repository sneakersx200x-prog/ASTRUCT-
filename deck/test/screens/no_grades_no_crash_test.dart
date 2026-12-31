import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

// A project with everything but its grades is the state every engineer works
// in on the way to a design: the geometry, the soil and the loads entered, and
// the concrete and the steel still to come. Every screen has to open on it.
void main() {
  testWidgets('grades cleared: which screens throw', (WidgetTester t) async {
    final Set<String> ids = <String>{};
    for (final NavGroup g in Nav.groups) {
      for (final NavItem i in g.items) {
        ids.add(i.id);
      }
    }
    final List<String> crashed = <String>[];
    final Map<String, int> quiet = <String, int>{};
    for (final String id in ids.toList()..sort()) {
      final List<String> seen = <String>[];
      final FlutterExceptionHandler? old = FlutterError.onError;
      FlutterError.onError = (FlutterErrorDetails d) => seen.add('${d.exception}\n${d.stack}');
      final Project p = referenceProject()
        ..setValue('slab', 'fcu', 0.0)
        ..setValue('slab', 'fy', 0.0);
      final AppState state = AppState(isAr: true, webFonts: false)
        ..openProject(p)
        ..navId = id;
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 3.0;
      await t.pumpWidget(AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: const Directionality(textDirection: TextDirection.rtl, child: AppShell()),
        ),
      ));
      await t.pump(const Duration(milliseconds: 200));
      await t.pump(const Duration(milliseconds: 200));
      final Object? e = t.takeException();
      FlutterError.onError = old;
      if (seen.isNotEmpty || e != null) {
        crashed.add('$id -> ${seen.isEmpty ? e : seen.first}');
      }
      quiet[id] = find.byType(Text).evaluate().length;
      state.dispose();
    }
    // Every screen opens on a project that has its geometry, its soil and its
    // loads and no grades. None of them may throw, and each has to say what is
    // missing: a page that dies in the reader's hand is the defect this exists
    // for, and a page that opens blank is the one next to it.
    expect(crashed, isEmpty,
        reason: 'these screens throw on a project with no grades: $crashed');
    expect(ids.length, greaterThan(25));
    for (final String id in ids) {
      expect(quiet[id], greaterThanOrEqualTo(3),
          reason: '$id prints ${quiet[id] ?? 0} strings and says nothing '
              'about what the project is missing');
    }
  });
}
