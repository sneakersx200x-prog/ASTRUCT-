// A new project asks for the three things its first screen cannot compute
// without: the plan, the two grades, and the exposure section the cover is read
// through. Before this, a project was created from a name and a grid, and every
// page then refused - the first thing a new user saw was a wall of refusals.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/loads/occupancy.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/projects_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('astruct-new-project'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('the three answers make a project that computes at once', () async {
    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState app = AppState(isAr: false, webFonts: false, store: store);
    addTearDown(app.dispose);

    final (Project p, _) = await app.createProject(
      'Villa',
      xSpans: <double>[5, 5, 5],
      ySpans: <double>[6, 6],
      floors: 3,
      storeyHeightM: 3.1,
      columnSideM: 0.5,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
      fcuMpa: 30,
      fyMpa: 420,
      exposureSection: 'second',
      occupancy: Occupancy.office,
      finishesKnm2: 1.5,
      plasterKnm2: 0.4,
      roofFinishesKnm2: 2.0,
      gConcKnm3: 25,
      roof: const RoofAnswers(
          accessible: false, rigid: true, slope: RoofSlope.flat),
    );

    // The use answers the floor's live load from table (4-1): the office row is
    // 2.5 kN/m2, and it is written through the same key the loads page writes.
    expect(p.maybeNumber('loads', 'live'), 2.5,
        reason: 'the use did not write the live load the table states');
    // The dead loads he typed are his, and the two he did not type are not
    // written at all: a blank is a gap, and the card names it.
    expect(p.maybeNumber('loads', 'finishes'), 1.5);
    expect(p.maybeNumber('loads', 'plaster'), 0.4);
    expect(p.maybeNumber('loads', 'partitions'), isNull,
        reason: 'a dead load he did not enter was written anyway');
    expect(p.maybeNumber('loads', 'extra'), isNull);
    expect(p.maybeNumber('loads', 'roofFinishes'), 2.0);
    expect(p.maybeNumber('loads', 'gConc'), 25);
    // The roof's three answers pick table (4-1)'s row, and its figure is what
    // is written: a horizontal roof that cannot be reached and is rigid is
    // 1.0 kN/m2, p.31.
    expect(p.maybeNumber('loads', 'roofLive'), 1.0,
        reason: 'the roof answers did not pick the table row');

    // The building and the materials are complete: no page refuses for them.
    expect(app.modelGaps, isEmpty,
        reason: 'a project created with the three answers still names a gap: '
            '${app.modelGaps}');

    // The cover is the project's, written from the tables for the section he
    // chose, and every design reads it.
    for (final String member in <String>['column', 'beam', 'slab', 'footing']) {
      expect(p.maybeNumber('cover', member), isNotNull,
          reason: 'the cover of the $member was not written');
      expect(p.maybeNumber('cover', member)! > 0, isTrue);
    }

    // Nothing on the board is waiting for a cover any more.
    final List<String> coverGaps = <String>[
      for (final dynamic r in app.checkRows())
        if ((r.check as dynamic).needsInput is String &&
            ((r.check as dynamic).needsInput as String).startsWith('cover'))
          (r.check as dynamic).needsInput as String,
    ];
    expect(coverGaps, isEmpty,
        reason: 'a row still waits for a cover after the section was chosen');
  });

  test('every label the form prints has its Arabic', () {
    // A display label used as a dictionary key prints English on an Arabic form
    // when the entry is missing, and nothing in the build says so. The labels
    // are checked against the dictionary here, one per value of the enum, so a
    // new use without its Arabic fails here instead of on his phone.
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    for (final Occupancy o in Occupancy.values) {
      expect(tr(o.labelKey), isNot(o.labelKey),
          reason: 'the use "${o.labelKey}" has no Arabic entry');
    }
  });

  testWidgets('the new-project sheet asks them in one place', (WidgetTester t) async {
    useLanguageForSession('en');
    addTearDown(clearLanguageOverride);
    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState app = AppState(isAr: false, webFonts: false, store: store);
    addTearDown(app.dispose);

    await t.pumpWidget(AppScope(
      state: app,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
        home: const Scaffold(body: ProjectsScreen()),
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));

    await t.tap(find.text(tr('New project')).first);
    // The sheet is a modal route and the page behind it is reading the store:
    // pumpAndSettle waits for an animation that never ends while that read is
    // in flight, so the sheet is given its own frames instead.
    for (int i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }

    expect(find.text(tr('Building')), findsOneWidget);
    expect(find.text(tr('The concrete and the steel')), findsOneWidget);
    expect(find.text(tr('Where it stands')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('new-exposure-section')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('new-grade-Concrete fcu')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('new-grade-Steel fy')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('new-occupancy')), findsOneWidget);
    expect(find.text(tr('What the building is used for')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('new-grade-Concrete unit weight')),
        findsOneWidget);
    for (final String key in <String>[
      'accessible-yes', 'accessible-no', 'rigid', 'flexible',
      'flat', 'to06', 'over06',
    ]) {
      expect(find.byKey(ValueKey<String>('new-roof-$key')), findsOneWidget,
          reason: 'the roof question is missing its "$key" answer');
    }
    for (final String key in <String>[
      'finishes', 'plaster', 'partitions', 'extra', 'roofFinishes',
    ]) {
      expect(find.byKey(ValueKey<String>('new-dead-$key')), findsOneWidget,
          reason: 'the form does not ask for the $key load');
    }
    // The sheet's own cell beside the field, from the one map that holds it.
    expect(find.text('Loads!C23'), findsOneWidget);
  });
}
