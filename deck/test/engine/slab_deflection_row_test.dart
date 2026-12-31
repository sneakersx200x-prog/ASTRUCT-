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
  double zeta1 = 2.00,
  double zeta2 = 1.20,
  // A project saved before the app opened with the three deflection numbers in
  // it. A project the app makes now carries them, marked as the app's; one
  // loaded from disk carries only what it was saved with, and that is the state
  // the "not entered" case is about.
  bool savedBeforeTheDefaults = false,
}) async {
  final AppState state = AppState(isAr: false, webFonts: false);
  addTearDown(state.dispose);
  // A page tall enough to lay every field out: the pickers are the last two,
  // and a lazily built list would not have them at all.
  tester.view.physicalSize = const Size(720, 4000);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  final Project project = savedBeforeTheDefaults
      ? Project(
          name: 'deflection',
          modules: <String, Map<String, dynamic>>{
            'slab': <String, dynamic>{},
          },
        )
      : Project(name: 'deflection');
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
    // Empty first: a field that already shows the number being typed fires no
    // change, and a page that was never given a new number is not a page the
    // engineer typed into. Clearing then typing is the write this helper is
    // about.
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    await tester.enterText(field, text);
    await tester.pumpAndSettle();
  }

  // The fields the page draws for `kSlabFields`, by their own keys: the grades,
  // the cover, and - when the case is about it - the sustained share of the
  // live load.
  await type('fcu', '30');
  await type('fy', '400');
  await type('cover', '20');
  // The two duration factors are the designer's (the print leaves the ages to
  // him), so every case states them: the engine has no default for them.
  // The two creep factors are a picker of the figure's four ages, not a field:
  // the age is picked, and the factor comes with it.
  Future<void> pick(String key, double zeta) async {
    final Finder field = find.byKey(ValueKey<String>(key));
    expect(field, findsOneWidget, reason: 'the page draws no picker for $key');
    await tester.tap(field);
    await tester.pumpAndSettle();
    final Finder option = find.textContaining(zeta.toStringAsFixed(2));
    expect(option, findsWidgets, reason: 'no option for $key = $zeta');
    await tester.tap(option.last);
    await tester.pumpAndSettle();
  }

  await pick('zeta1', zeta1);
  await pick('zeta2', zeta2);
  if (sustained != null) await type('sustainedLiveFraction', '$sustained');

  // The page's own write, read back: the design below is only a test of the
  // engine if the numbers actually landed in the project.
  expect(
    project.maybeNumber('slab', 'fcu'),
    30,
    reason: 'the grade typed on the page did not reach the project',
  );
  expect(project.maybeNumber('cover', 'slab'), 20);
  // The share the project holds after the page has been drawn and typed into:
  // the number typed, or - when nothing was typed - the app's own default on a
  // project it made, and nothing at all on one saved before that default.
  expect(
    project.maybeNumber('slab', 'sustainedLiveFraction'),
    sustained ?? (savedBeforeTheDefaults ? null : kSustainedLiveDefault),
    reason: 'the sustained share typed on the page did not reach the project',
  );
  expect(
    project.maybeNumber('slab', defaultMarkKey(kSustainedLiveStoreKey)) != null,
    sustained == null && !savedBeforeTheDefaults,
    reason: 'the mark says "the app chose this number": it is there for the '
        'default and gone the moment a number is typed',
  );
  expect(project.maybeNumber('slab', 'zeta2'), zeta2);
  return project;
}

BuildingModel _model(Project project) => BuildingModel.forTests(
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
    final Check row = _deflectionRow(
      await _projectFromPage(tester, savedBeforeTheDefaults: true),
    );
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

  testWidgets('the sustained share moves the total once the two factors '
      'differ', (WidgetTester tester) async {
    // The share is what Eq 4-73 multiplies, and Eq 4-80 weighs it by
    // (alpha1 - alpha2). With five years against three months that difference
    // is exactly 1, the share cancels out of the sum, and the field looks like
    // it does nothing. At six months the difference is 0.80 and the number
    // moves - which is the proof that it is read and used.
    //
    // The direction is the printed equation's, not this test's: the late live
    // load enters with coefficient 1 and the sustained share with
    // (alpha1 - alpha2) = 0.80, so a larger share makes the after-finishes part
    // SMALLER by 0.20 of the change. That reads backwards and it is what the
    // page prints (ch4-page-reads.tsv row 166); the test holds the field to
    // having an effect, not to a direction this file would have to invent.
    final Check low = _deflectionRow(
      await _projectFromPage(tester, sustained: 0.1, zeta2: 1.20),
    );
    final Check high = _deflectionRow(
      await _projectFromPage(tester, sustained: 0.6, zeta2: 1.20),
    );
    expect(low.value, isNotNull);
    expect(high.value, isNotNull);
    expect(
      high.value,
      isNot(closeTo(low.value!, 1e-6)),
      reason: 'the sustained share has to move the number: ${low.value} '
          'against ${high.value}',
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
