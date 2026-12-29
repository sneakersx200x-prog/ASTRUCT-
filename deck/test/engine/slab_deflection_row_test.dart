// The slab's deflection is a row the screens read, and a panel on 6 kN/m2 of
// live load takes no exemption from the calculation.
//
// Two things are tested here, and the second is the one that matters:
//
//  1. `slabClauseChecks` carries a deflection row, and a panel with no sustained
//     share of the live load entered says NOT COMPUTED rather than passing on
//     the instantaneous part alone.
//  2. A panel on 6 kN/m2 takes no waiver - not through the engine, and not
//     through the layout, which used to hand the waiver `true` for both of
//     cl 4-3-2's declarations and `2.0` for the live load in `panelWithinClause`.
//
// The project's numbers are typed on the slab page, not written into it from
// here: a test that writes a storage key by hand pins the shape of storage and
// tests the way the screen writes rather than the screen. The page's own write
// is what puts the grades, the cover and the sustained share in the project,
// and `dead_storage_key_test` is the guard that keeps it that way.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/layout/layout_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

const LoadModel _loads = LoadModel(
  slabThicknessM: 0.14,
  concreteKnm3: 25,
  sdlKnm2: 3,
  liveKnm2: 6,
  deadFactor: 1.4,
  liveFactor: 1.6,
  wallKnm2: 0,
  wallHeightM: 0,
);

/// A save that keeps the project in memory: this file is about the numbers
/// reaching the project, not about the file the store writes.
Future<SaveResult> _keep(Project p) async =>
    SaveResult.saved(DateTime(2026, 12, 30));

Widget _page(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: Scaffold(body: child),
  ),
);

/// The project as the slab page leaves it, with the grades and the cover typed
/// in and [sustained] typed only when the case is about it.
///
/// The indices are `kSlabFields`': 0 fcu, 1 fy, 2 cover, 13 the sustained part
/// of the live load. A field left blank is a value nobody entered, which is the
/// state the first case is about.
Future<Project> _projectFromPage(
  WidgetTester tester, {
  double? sustained,
}) async {
  final AppState state = AppState(isAr: false, webFonts: false);
  addTearDown(state.dispose);
  final Project project = Project(name: 'deflection');
  state.openProject(project);

  await tester.pumpWidget(
    _page(state, SlabScreen(project: project, save: _keep)),
  );
  await tester.pumpAndSettle();

  Future<void> type(String key, String text) async {
    final Finder field = find.byKey(ValueKey<String>(key));
    expect(
      field,
      findsOneWidget,
      reason: 'the page draws no field for $key',
    );
    await tester.enterText(field, text);
    await tester.pumpAndSettle();
  }

  // The fields the page draws for `kSlabFields`, by their own keys: the grades,
  // the cover, and - when the case is about it - the sustained share of the
  // live load.
  await type('fcu', '30');
  await type('fy', '400');
  await type('cover', '20');
  if (sustained != null) await type('sustainedLiveFraction', '$sustained');

  // The page's own write, read back: the design below is only a test of the
  // engine if the numbers actually landed in the project.
  expect(
    project.maybeNumber('slab', 'fcu'),
    30,
    reason: 'the grade typed on the page did not reach the project',
  );
  expect(project.maybeNumber('cover', 'slab'), 20);
  expect(
    project.maybeNumber('slab', 'sustainedLiveFraction'),
    sustained,
    reason: 'the sustained share typed on the page did not reach the project',
  );
  return project;
}

BuildingModel _model(Project project) => BuildingModel(
  xSpans: const <double>[5, 5, 5],
  ySpans: const <double>[6, 6],
  floors: 5,
  loads: _loads,
  inputs: ProjectInputs(
    project: project,
    beamWidthMm: 250,
    columnLeastDimensionMm: 500,
  ),
);

Check _deflectionRow(Project project) {
  final SlabPanels panels = slabPanelsForModel(_model(project));
  expect(
    panels.panels,
    isNotEmpty,
    reason: 'the panels were refused: ${panels.missing.join(' · ')} '
        '${panels.refused.join(' · ')}',
  );
  final TwoWayDesign design = panels.panels.first.design;
  final List<Check> rows = slabClauseChecks(design, elementId: 'S1');
  final List<Check> deflection = rows
      .where((Check c) => c.id == 'deflection')
      .toList();
  expect(
    deflection,
    hasLength(1),
    reason: 'the deflection row is missing from the panel\'s checks: '
        '${rows.map((Check c) => c.id).join(', ')}',
  );
  return deflection.single;
}

void main() {
  testWidgets('a panel with no sustained live share entered says NOT COMPUTED', (
    WidgetTester tester,
  ) async {
    final Check row = _deflectionRow(await _projectFromPage(tester));
    expect(
      row.verdict,
      CheckVerdict.notComputed,
      reason:
          'the total includes the after-finishes part, which Eq 4-80 builds on '
          'the sustained share: «${row.noteEn}»',
    );
    expect(row.fillInEn, contains('sustained part of the live load'));
    expect(
      row.value,
      isNotNull,
      reason: 'the instantaneous part is computed and printed beside the state',
    );
  });

  testWidgets('with the share entered the row is the total against L/250', (
    WidgetTester tester,
  ) async {
    final Check row = _deflectionRow(
      await _projectFromPage(tester, sustained: 0.3),
    );
    expect(row.verdict, isNot(CheckVerdict.notComputed));
    expect(row.limit, isNotNull);
    expect(
      row.noteEn,
      contains('Eq 4-74'),
      reason: 'the limit the total is held to names its equation',
    );
    expect(
      row.noteEn,
      contains('Eq 4-76'),
      reason: 'and the instantaneous live part names its own: «${row.noteEn}»',
    );
  });

  test('a slab on 6 kN/m2 of live load takes no waiver', () {
    // The layout path, which is where the two declarations were written out as
    // true and the live load defaulted to 2.0 in `panelWithinClause`. 6 m by 6 m
    // at 200 mm is far over Table (4-10)'s 31 for both ends continuous, so on a
    // stand-in 2.0 it was exempt.
    final LayoutSuggestion layout = suggestColumnLayout(
      SiteInput(
        boundary: const <SitePoint>[
          SitePoint(0, 0),
          SitePoint(12, 0),
          SitePoint(12, 12),
          SitePoint(0, 12),
        ],
        floors: 5,
        liveLoadKnm2: 6,
        slabThicknessMm: 200,
        fyMpa: 400,
        fcuMpa: 30,
        ordinaryUse: true,
        finishesTolerate: true,
      ),
    );
    expect(layout.panels, isNotEmpty, reason: 'no panel was planned');
    for (final LayoutPanel p in layout.panels) {
      expect(
        p.waiverApplies,
        isFalse,
        reason: 'the table stops at 5 kN/m2 and this panel carries 6',
      );
    }
  });

  test('and the same panel on 4 kN/m2 is exempt, so the 6 was the difference', () {
    final LayoutSuggestion layout = suggestColumnLayout(
      SiteInput(
        boundary: const <SitePoint>[
          SitePoint(0, 0),
          SitePoint(12, 0),
          SitePoint(12, 12),
          SitePoint(0, 12),
        ],
        floors: 5,
        liveLoadKnm2: 4,
        slabThicknessMm: 200,
        fyMpa: 400,
        fcuMpa: 30,
        ordinaryUse: true,
        finishesTolerate: true,
      ),
    );
    expect(layout.panels, isNotEmpty);
    expect(
      layout.panels.any((LayoutPanel p) => p.waiverApplies),
      isTrue,
      reason:
          'the control: if this fails the test above proves nothing about the '
          'live load',
    );
  });
}
