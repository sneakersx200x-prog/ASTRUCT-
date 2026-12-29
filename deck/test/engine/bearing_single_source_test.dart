// One number, one home: the allowable bearing capacity.
//
// It used to have two. The soil card on the Inputs screen wrote
// `soil/bearing` (workbook Inputs!C90) and printed it back; the footings card
// wrote `footings/qAllow`, and the footing engine read that one first. An
// engineer could type 175 in the soil card, read 175 on it, and have every pad
// in the building sized on a 200 that was still sitting in the other key. The
// number on the screen was not the number in the design.
//
// The tests below hold the rule the fix rests on:
//   the value is written in one place, the soil card;
//   the engine reads that place, so what is typed is what is designed on;
//   the footings card prints it and does not own it - if it ever writes a
//   second home again, the last tests here go red.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/footings_for_3d.dart' as three_d;
import 'package:astruct/engine/input/project/geotech_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart'
    show MaterialsReadiness;
import 'package:astruct/engine/input/project/soil_inputs.dart';
import 'package:astruct/engine/results/project_reading.dart' as reading;
import 'package:astruct/engine/results/service_ratio_read.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/screens/inputs/soil_section.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// A project with the soil card filled in and every footings field the design
/// needs, so a test can change one number and read the design back.
Project _project({double? bearing, double? legacyBearing}) => Project(
  name: 'B',
  modules: <String, Map<String, dynamic>>{
    'soil': <String, dynamic>{
      if (bearing != null) 'bearing': bearing,
      'foundingDepth': 1.5,
      'unitWeight': 18,
    },
    'footings': <String, dynamic>{
      if (legacyBearing != null) 'qAllow': legacyBearing,
      'foundingDepth': 1.5,
      'cover': 50,
      'fcu': 30,
      'fy': 400,
      'serviceRatio': 1.4,
      'soilDensity': 18,
      'concreteDensity': 25,
    },
  },
);

FootingResult _row(FootingsConfig config) =>
    FootingsDesign(config, <FootingInput>[
      FootingInput(
        code: 'B-G1',
        type: FootingType.interior,
        puKN: 1000,
        deadKN: 1000 / 1.4,
        columnBMm: 450,
        columnHMm: 450,
        mxKNm: 0,
        myKNm: 0,
      ),
    ]).results.first;

void main() {
  test('the number typed in the soil card is the number the engine designs on',
      () {
    final Project p = _project(bearing: 175);

    expect(typedBearingOf(p).value, 175);
    expect(typedBearingOf(p).source, BearingSource.soil);

    // The one function the 3D, the plates and the page read: no layers in this
    // project, so it is the typed number, and it is the soil card's.
    expect(bearingKpaOf(p).kpa, 175);
    expect(bearingKpaOf(p).fromLayers, isFalse);

    // Both readers of the project's footings config - the 3D's and the
    // quantities board's - come back with the soil card's number.
    expect(three_d.footingsConfigOf(p).qAllow, 175);
    final ({FootingsConfig config, List<String> assumed}) read =
        reading.footingsConfigOf(
          p,
          const MaterialsReadiness(
            fcu: 30,
            fy: 400,
            unset: <String>[],
            demo: false,
          ),
        );
    expect(read.config.qAllow, 175);

    // And the design itself is sized on it: the utilisation is the gross
    // pressure over 175, not over anything else the project might hold.
    final FootingResult r = _row(three_d.footingsConfigOf(p));
    expect(r.utilisation, isNotNull);
    expect(r.utilisation! * 175, closeTo(r.maxGrossPressure!, 1e-9));
  });

  test('a project saved before the move still designs on its own number, and '
      'says it is the old field', () {
    final Project p = _project(legacyBearing: 250);

    expect(typedBearingOf(p).value, 250);
    expect(typedBearingOf(p).source, BearingSource.legacy,
        reason: 'the old footings key is read, and named as the old key: a '
            'project saved before the soil card wrote this must not lose its '
            'design to a migration');
    expect(bearingKpaOf(p).kpa, 250);
    expect(bearingKpaOf(p).note, contains('older project'),
        reason: 'the row says where it came from, so a design on the old field '
            'never reads as a design on the soil card');
  });

  test('a project that holds both reads the soil card, and the soil card takes '
      'the old key out when it writes', () {
    final Project p = _project(bearing: 175, legacyBearing: 200);
    expect(typedBearingOf(p).value, 175,
        reason: 'two keys with two numbers is the bug this test exists for: '
            'the one the engineer sees on the soil card is the one that wins');
    expect(bearingKpaOf(p).kpa, 175);

    setBearing(p, 180);
    expect(p.maybeNumber(kSoilModule, kSoilBearingKey), 180);
    expect(p.maybeNumber(kLegacyFootingsModule, kLegacyBearingKey), isNull,
        reason: 'the old home is taken out, so the project cannot carry two '
            'bearing capacities again');
    expect(typedBearingOf(p).source, BearingSource.soil);
  });

  test('an emptied soil card is a number withdrawn, not a zero', () {
    final Project p = _project(bearing: 175);
    setBearing(p, null);
    expect(typedBearingOf(p).value, isNull);
    expect(typedBearingOf(p).source, BearingSource.none);
    expect(bearingKpaOf(p).known, isFalse);
    expect(three_d.footingsConfigOf(p).qAllow, isNull);
  });

  test('the footings card has no field that writes the bearing capacity', () {
    // The rule, at the level of the list the card builds its inputs from: a
    // field here is a writer. The bearing capacity is the soil card's, so it
    // must not appear among them under either name.
    final List<String> writers = <String>[
      for (final FootingField f in kFootingFields) f.key,
    ];
    expect(writers, isNot(contains('qAllow')),
        reason: 'a qAllow field on this card is the second home the engine used '
            'to read while the engineer was looking at the soil card');
    expect(writers, isNot(contains('bearing')),
        reason: 'the bearing capacity is written by the soil card alone; this '
            'card reads it and says where it came from');
  });

  testWidgets('the soil card reads the old field too, and says the same '
      'sentence the footings card says', (WidgetTester tester) async {
    // The two cards on one project must not show a number and a dash for the
    // same value: the footings card said 'from the footings field of an older
    // project' while the soil card, which reads its own key only, showed an
    // empty cell.
    final Project p = _project(legacyBearing: 250);
    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(p);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          home: Scaffold(body: SoilSection(project: state.project)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('250'), findsOneWidget,
        reason: 'the number the design runs on is the number this card shows, '
            'even when it still lives in the older field');
    expect(
      find.text(tr('from the footings field of an older project')),
      findsOneWidget,
      reason: 'and it says where it came from, in the same words the footings '
          'card uses',
    );
  });

  testWidgets('the footings page prints the soil card\'s number, not the old '
      'key it still holds', (WidgetTester tester) async {
    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);
    // The project the bug needed: 175 where the engineer looks, 200 in the key
    // the design used to read first.
    state.openProject(_project(bearing: 175, legacyBearing: 200));

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          home: const Scaffold(body: FootingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Finder shown = find.byKey(const ValueKey<String>('bearing-read-only'));
    expect(shown, findsOneWidget);
    expect(
      tester.widget<Text>(shown).data,
      contains('175'),
      reason: 'the page must print the number the design is sized on; it used '
          'to print the footings key while the soil card printed its own',
    );

    // And the page did not write a second home while it was on screen.
    expect(
      state.project!.maybeNumber(kLegacyFootingsModule, kLegacyBearingKey),
      200,
      reason: 'this card does not write the bearing capacity at all',
    );
    expect(find.byKey(const ValueKey<String>('qAllow')), findsNothing,
        reason: 'a text field keyed qAllow on this page is a second writer');
  });

  test('a project with no loads and no typed ratio has no ratio at all', () {
    // The fourth case: nothing to compute and nothing typed is not zero and not
    // a stored number - it is the state for a number nobody entered. Without
    // this the fix that lets a typed ratio stand on its own could be widened to
    // return a number that was never there, and the other seven tests would
    // stay green.
    // A project with nothing entered: no loads, and no ratio typed on the card.
    final Project p = Project(name: 'empty');
    expect(serviceRatioReadOf(p).ratio, isNull);
    expect(serviceRatioReadOf(p).source, ServiceRatioSource.missing);
  });
}
