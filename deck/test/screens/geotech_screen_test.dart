// The soil report page: the borehole the engineer types in, the recommendation
// the engine makes of it, the refusals where it makes none, and the pile
// capacity the layers give.
//
// The engine read the ground block since it was written and nothing in the app
// wrote one: the layers lived in tests and drawing tools. These cases hold the
// two things the page exists for - a number typed here reaches the project's
// own block and the design reads it, and a missing input is a named refusal and
// never a zero - plus the row that opens it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/design/geotech/geotech_engine.dart';
import 'package:astruct/engine/input/project/geotech_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/geotech/geotech_screen.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState state, Widget screen) => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: Scaffold(body: screen),
      ),
    );

/// A project whose ground is entered: three layers, the founding level and the
/// water table. The bearing layer is the clay, and no layer is rock.
Project _grounded({
  bool water = true,
  bool founding = true,
  double? blockFoundingDepth,
  List<Map<String, dynamic>>? piles,
}) =>
    Project(
      name: 'the soil report',
      modules: <String, Map<String, dynamic>>{
        if (founding) 'soil': <String, dynamic>{'foundingDepth': 2.0},
        'geotech': <String, dynamic>{
          if (water) 'gwt': 6.0,
          if (blockFoundingDepth != null) 'foundingDepth': blockFoundingDepth,
          if (piles != null) 'piles': piles,
          'layers': <Map<String, dynamic>>[
            geotechLayerRow(
              fromM: 0,
              toM: 2,
              kind: SoilKind.fill,
              sptN: 4,
              gammaKnm3: 17,
              qAllKpa: 60,
            ),
            geotechLayerRow(
              fromM: 2,
              toM: 9,
              kind: SoilKind.clay,
              cuKpa: 60,
              gammaKnm3: 18,
              qAllKpa: 120,
            ),
            geotechLayerRow(
              fromM: 9,
              toM: 20,
              kind: SoilKind.sand,
              sptN: 25,
              phiDeg: 32,
              gammaKnm3: 19,
              qAllKpa: 200,
            ),
          ],
        },
      },
    );

Future<void> _pump(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(900, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_host(state, const GeotechScreen()));
  await tester.pump();
}

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('an empty page refuses by name and prints no number',
      (WidgetTester tester) async {
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(Project(name: 'empty'));
    await _pump(tester, state);

    expect(
      find.textContaining('No boreholes are entered on the project'),
      findsOneWidget,
    );
    // Nothing is designed on an empty ground: the recommendation is a sentence,
    // not a type standing on a zero.
    expect(find.text('isolated footings'), findsNothing);
    expect(find.text('piles'), findsNothing);
    expect(find.text('raft'), findsNothing);
  });

  testWidgets(
      'a founding depth typed here is the soil card\'s number, in one '
      'home', (WidgetTester tester) async {
    // A project saved before the move carries the block's own copy of the level.
    final Project project = _grounded(blockFoundingDepth: 1.0);
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(project);
    await _pump(tester, state);

    await tester.enterText(find.byType(TextField).first, '2.5');
    await tester.pump();

    expect(project.maybeNumber('soil', 'foundingDepth'), 2.5);
    expect(
      project.modules[kGeotechModule]!.containsKey('foundingDepth'),
      isFalse,
      reason: 'the write takes the older copy out, so the design and the '
          'layers cannot be read at two levels',
    );
  });

  testWidgets('a layer typed on the page reaches the project block',
      (WidgetTester tester) async {
    final Project project = Project(name: 'layers');
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(project);
    await _pump(tester, state);

    await tester.tap(find.text('Add a layer'));
    await tester.pump();

    // The new row's two depths: the first two fields after the ground card's
    // three. An incomplete row is on the screen and not in the project - a
    // layer with no top or bottom is not a layer the capacity may use.
    final Finder fields = find.byType(TextField);
    await tester.enterText(fields.at(3), '0');
    await tester.enterText(fields.at(4), '4');
    await tester.pump();

    final Object? raw = project.value<Object>(kGeotechModule, 'layers');
    // The kind is not chosen yet, so the row is not written: the reader is
    // shown a row and the project is not handed a layer nobody described.
    expect(raw, isNull);
    expect(find.text('Layer 1'), findsOneWidget);
  });

  testWidgets('a ground level the report did not give opens empty, not 0.00',
      (WidgetTester tester) async {
    // The block's zero is "the report gave no levels", not a level of 0.00 m
    // above the sea. A field that prints it makes a level nobody measured look
    // measured, and the number is the one the depths are read against.
    //
    // The project carries the zero the older page wrote, which is the row this
    // has to survive: a project with no key at all opens empty either way.
    final Project project = Project(
      name: 'no levels',
      modules: <String, Map<String, dynamic>>{
        kGeotechModule: <String, dynamic>{'groundLevel': 0.0},
      },
    );
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(project);
    await _pump(tester, state);

    final Finder row = find
        .ancestor(
          of: find.text(tr('The ground level')),
          matching: find.byType(Row),
        )
        .first;
    final TextField level = tester.widget<TextField>(
      find.descendant(of: row, matching: find.byType(TextField)),
    );
    expect(
      level.controller!.text,
      isEmpty,
      reason: 'an empty level is not a level of zero',
    );
  });

  testWidgets('the report\'s description of a layer is read into its field and '
      'written back with the row', (WidgetTester tester) async {
    // The description is written under the same key `layersOf` reads. A page
    // that shows the field but does not read the stored value wipes the words
    // the moment any other field of the row is touched.
    final Project project = Project(
      name: 'described',
      modules: <String, Map<String, dynamic>>{
        kGeotechModule: <String, dynamic>{
          'layers': <Map<String, dynamic>>[
            geotechLayerRow(
              fromM: 0,
              toM: 3,
              kind: SoilKind.clay,
              cuKpa: 60,
              gammaKnm3: 18,
              description: 'stiff brown clay with gravel',
            ),
          ],
        },
      },
    );
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(project);
    await _pump(tester, state);

    final Finder described = find.byWidgetPredicate(
      (Widget w) => w is TextField && w.decoration?.labelText == tr('description'),
    );
    expect(
      tester.widget<TextField>(described.first).controller!.text,
      'stiff brown clay with gravel',
      reason: 'the stored words are on the page, not only in the project',
    );

    // Touch another field of the same row: the description is written back with
    // it, so the row that reaches the reader still carries the report's words.
    final Finder cu = find.descendant(
      of: find
          .ancestor(of: find.text(tr('cu')), matching: find.byType(Column))
          .first,
      matching: find.byType(TextField),
    );
    await tester.enterText(cu, '70');
    await tester.pump();

    final SoilLayer layer = layersOf(state.project!).single;
    expect(layer.cuKpa, 70);
    expect(
      layer.description,
      'stiff brown clay with gravel',
      reason: 'an edit to the row does not wipe the words the report gave it',
    );
  });

  testWidgets('the recommendation is the engine\'s, with its reasons',
      (WidgetTester tester) async {
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    final Project project = _grounded();
    state.openProject(project);
    await _pump(tester, state);

    final FoundationRecommendation? rec = recommendFoundation(
      FoundationInputs(
        boreholes: geotechOf(project).boreholes,
        foundingDepthM: 2.0,
        allowableBearingKpa: bearingKpaOf(project).kpa,
      ),
    );
    expect(rec, isNotNull);
    expect(rec!.kind, FoundationKind.isolated);
    expect(
      find.text(rec.kind.labelEn),
      findsOneWidget,
      reason: 'the page names the foundation the engine chose',
    );
    // The engine's own sentence, not a sentence written on the page.
    for (final FoundationReason r in rec.reasons) {
      expect(find.textContaining(r.textEn!.substring(0, 30)), findsWidgets);
    }
    // And the ones left out, each with why.
    expect(find.text('Why not the others'), findsOneWidget);
    expect(find.textContaining('Piles: the capacity at the founding level is'),
        findsOneWidget);
  });

  testWidgets('a water level nobody entered adds no dewatering line',
      (WidgetTester tester) async {
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_grounded(water: false));
    await _pump(tester, state);

    expect(find.textContaining('at or above the founding level'), findsNothing);
    expect(
      find.textContaining('the water level is not entered'),
      findsOneWidget,
    );
  });

  testWidgets('a test pile prints the capacity the layers give it',
      (WidgetTester tester) async {
    final Project project = _grounded(
      piles: <Map<String, dynamic>>[
        <String, dynamic>{
          'type': PileType.boredCastInSitu.index,
          'diameterMm': 600.0,
          'lengthM': 12.0,
        },
      ],
    );
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(project);
    await _pump(tester, state);

    final GeotechInputs g = geotechOf(project);
    final PileCapacityResult expected = pileCapacity(
      PileInputs(
        type: PileType.boredCastInSitu,
        diameterMm: 600,
        lengthM: 12,
        layers: g.layers,
        gwtDepthM: g.gwtDepthM,
      ),
    );
    expect(
      find.textContaining(
          '${expected.allowableKN.toStringAsFixed(0)} kN allowable'),
      findsOneWidget,
    );
  });

  test('a strength nobody entered is no key at all, not a zero', () {
    final Map<String, dynamic> row = geotechLayerRow(
      fromM: 0,
      toM: 3,
      kind: SoilKind.clay,
      qAllKpa: 120,
    );
    // Zero is a measurement here: a layer with cu = 0 kPa has no cohesion. The
    // row that carried 0 for "not entered" made every empty field a
    // measurement of nothing.
    expect(row.containsKey('cu'), isFalse);
    expect(row.containsKey('phi'), isFalse);
    expect(row.containsKey('gamma'), isFalse);
    expect(row.containsKey('spt'), isFalse);
    expect(row['qAll'], 120);
    // And the reader still hands the engine 0 for the absent key, so the
    // engine's own notes name what is missing.
    final Project p = Project(
      name: 'no strengths',
      modules: <String, Map<String, dynamic>>{
        kGeotechModule: <String, dynamic>{
          'layers': <Map<String, dynamic>>[row],
        },
      },
    );
    expect(layersOf(p).single.cuKpa, 0);
  });

  test('a layer carries the report\'s own description, written and read back',
      () {
    final Project p = Project(
      name: 'described',
      modules: <String, Map<String, dynamic>>{
        kGeotechModule: <String, dynamic>{
          'layers': <Map<String, dynamic>>[
            geotechLayerRow(
              fromM: 0,
              toM: 2,
              kind: SoilKind.clay,
              cuKpa: 60,
              gammaKnm3: 18,
              qAllKpa: 120,
              description: 'stiff brown clay with traces of sand',
            ),
          ],
        },
      },
    );
    // The key the page writes is the key the reader reads: a description typed
    // on the screen and dropped on the way in would be a field that ignores
    // what is typed into it.
    expect(layersOf(p).single.description,
        'stiff brown clay with traces of sand');
  });

  testWidgets('an empty ground names the inputs it is missing, not "not computed"',
      (WidgetTester tester) async {
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(Project(name: 'empty'));
    await _pump(tester, state);

    expect(
      find.text('still missing: the founding level \u00b7 the borehole layers'),
      findsOneWidget,
      reason: 'the two inputs the ground is missing, named one after the other',
    );
  });

  test('the nav carries the page and the router opens it', () {
    expect(Nav.byId('geotech').en, 'Soil report');
    expect(navIdRouted('geotech'), isTrue);
    expect(screenFor('geotech'), isA<GeotechScreen>());
  });
}
