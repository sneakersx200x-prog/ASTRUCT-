// Every screen in the app's own table, on a project that has a place.
//
// The site gate shut the wind and seismic pages until the project says where it
// is, and that is right. What went wrong is the other side of it: two screen
// tests kept counting rows on a state with no project, so the page they measured
// was the gate card, and they had been red since the gate landed without anyone
// noticing - a test that expects a gate cannot notice a page that shows one when
// it should not.
//
// So this test asks the question the other way round, once, for every screen:
// the project has a place, so no screen may show the gate. A screen added to
// `Nav.all` is measured without anybody remembering to add it here.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/site/site_gate.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/site_gate_card.dart';

import '../support/census_project.dart';

void main() {
  testWidgets('no screen shows the site gate on a project that has a place', (
    WidgetTester t,
  ) async {
    final Directory dir = Directory('/tmp/no-gate-projects');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);

    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState state = AppState(
        isAr: true, themeMode: ThemeMode.light, webFonts: false, store: store);
    addTearDown(state.dispose);

    await t.runAsync(() async {
      final Project p = await censusProject(state, store: store, withWall: true);
      // Cairo is a place in the code's own table: the project now says where it
      // is, and every gate that asks for a place has its answer.
      p.setValue('climate', kClimateInputKey,
          encodeClimateInput(const ClimateInput(placeId: 'cairo')));
      await store.save(p);
    });

    // The fixture itself, before a screen is drawn: a project whose gate is shut
    // would make every screen below fail for the right reason and the wrong
    // subject.
    expect(siteGateOf(state.project).isOpen, isTrue,
        reason: 'the fixture project has no place, so this test measures the '
            'gate and not the screens');

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) => Directionality(
          textDirection: TextDirection.rtl,
          child: w ?? const SizedBox.shrink(),
        ),
        home: const AppShell(),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));

    final List<String> gated = <String>[];
    for (final NavItem item in Nav.all) {
      state.setNav(item.id);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 20));
      if (find.byType(SiteGateCard).evaluate().isNotEmpty) gated.add(item.id);
    }

    expect(
      gated,
      isEmpty,
      reason: 'these screens show the site gate on a project that has a place: '
          '${gated.join(', ')}',
    );
  });
}
