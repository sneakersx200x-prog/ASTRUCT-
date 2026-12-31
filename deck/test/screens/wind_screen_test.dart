// The wind page: the refusals where a number is not computed, the chain where it
// is, and the row that opens it.
//
// The engine has computed chapter 7 since it was written and no page asked it.
// The two things this holds are the two the page exists for: an empty input is a
// named refusal and never a zero, and a stated building prints the engine's own
// numbers with the page each one was read from.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/design/wind/wind_engine.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/wind_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';
import 'package:astruct/screens/wind/wind_screen.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// Cairo, V = 33 m/s, C_t = C_s = 1.00: the chapter's own example, which prints
/// q = 0.68.
const WindInputs _stated = WindInputs(
  route: WindRoute.ordinary,
  site: WindSite.cairo,
  terrain: WindTerrain.flat,
  exposure: WindExposure.a,
  heightM: 12,
  lengthM: 20,
  widthM: 15,
  direction: WindDirection.onLongFace,
  buildingKind: WindBuildingKind.rectangular,
  openings: WindOpenings.allFour,
  csEntered: 1.0,
  material: WindStructureMaterial.concrete,
  internalHeightM: 6,
);

/// The page designs nothing until the project has a place, so every test that
/// wants the chain past the gate opens one here.
Project _placed() => Project(
  name: 'W',
  modules: <String, Map<String, dynamic>>{
    kClimateModule: <String, dynamic>{
      kClimateInputKey: encodeClimateInput(const ClimateInput(
        placeId: 'cairo',
        windSite: 'cairo',
        seismicPlace: 'القاهرة',
      )),
    },
  },
);

Widget _host(AppState state, Widget screen) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: Scaffold(body: screen),
  ),
);

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('an empty page names what it is missing and prints no number',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    await tester.pumpWidget(_host(state, const WindScreen()));
    await tester.pump();

    // The page has a gate in front of it now: a project with no place is not
    // designed for, because the speed, the exposure and the zone are read from
    // the place and from nothing else. The gate is what an empty page says.
    expect(
      find.textContaining('This page designs nothing until the project has a '
          'place'),
      findsWidgets,
      reason: 'an empty project must open on the site gate, not on a chain',
    );
    // And the method refusal is what the gate is holding back, not a number.
    expect(find.textContaining('the design method is not chosen'), findsNothing);
    // The refusal is a sentence, not the engine's code: a code broken over two
    // lines is not a word an engineer reads.
    expect(find.textContaining('WIND_ROUTE_NOT_SET'), findsNothing);
    // Nothing computed: the gate carries no strip at all, and no zero.
    expect(find.text('0.00'), findsNothing);
    expect(find.text('0.0'), findsNothing);
  });

  testWidgets('a stated building prints the engine\'s own chain',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_placed());
    await tester.pumpWidget(
      _host(state, const WindScreen(initial: WindPage(inputs: _stated))),
    );
    await tester.pump();

    final WindPath path = windFor(_stated).path!;
    // q = 0.68 kN/m2, the number the chapter prints for its own example.
    expect(find.text('0.68'), findsWidgets);
    expect(find.text(path.qKnm2.toStringAsFixed(3)), findsWidgets);
    expect(find.text(path.totalForceKn.toStringAsFixed(1)), findsWidgets);
    // The provenance is on the page: the table the speed came from.
    expect(find.textContaining('table (7-1)'), findsWidgets);
    // And no refusal is left standing beside a number.
    expect(find.text('NOT COMPUTED'), findsNothing);
  });

  testWidgets('a choice is written into the project', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final Project project = _placed();
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(project);
    await tester.pumpWidget(_host(state, const WindScreen()));
    await tester.pump();

    await tester.tap(find.text('An ordinary building'));
    await tester.pump();

    final WindPage? saved = decodeWindPage(
      project.value<String>(kWindModule, kWindInputKey),
    );
    expect(saved, isNotNull);
    expect(saved!.inputs.route, WindRoute.ordinary);
  });

  test('the nav carries the page and the router opens it', () {
    expect(Nav.byId('wind').en, 'Wind');
    expect(Nav.all.where((dynamic i) => i.id == 'wind').length, 1);
    expect(screenFor('wind'), isA<WindScreen>());
  });
}
