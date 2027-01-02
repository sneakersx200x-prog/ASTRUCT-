// One number, one home: the founding level and the soil unit weight.
//
// The bearing capacity was the first of the soil card's numbers to move to one
// home (test/engine/bearing_single_source_test.dart). The other two were still
// in the state it was in before: the soil card wrote `soil/foundingDepth` and
// `soil/unitWeight` and nothing read them, while the footings card wrote
// `footings/foundingDepth` and `footings/soilDensity` and the engine read those.
// An engineer could read 1.5 m and 18 kN/m3 on the soil card and have every pad
// in the building designed at 2.0 m and weighed on 20.
//
// The tests below hold the rule the fix rests on:
//   the number lives under the soil card's key, and the footings card's two
//   fields write that key, so the two screens cannot show two numbers;
//   the engine, the 3D and the reading all go through one reader;
//   a project saved before the move keeps its number, and the screen that prints
//   it says which old field it came from;
//   a write takes every older home out.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/footings_for_3d.dart' as three_d;
import 'package:astruct/engine/input/project/geotech_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/soil_inputs.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/screens/inputs/soil_section.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart' show FootingsConfig;
import 'package:astruct/engine/input/text/language.dart';

/// A project with the soil card filled in and the footings fields the design
/// needs, so a test can move one number and read the design back.
Project _project({
  double? cardDepth,
  double? cardUnitWeight,
  double? oldDepth,
  double? oldDensity,
  double? blockDepth,
}) => Project(
  name: 'S',
  modules: <String, Map<String, dynamic>>{
    'soil': <String, dynamic>{
      'bearing': 175.0,
      if (cardDepth != null) 'foundingDepth': cardDepth,
      if (cardUnitWeight != null) 'unitWeight': cardUnitWeight,
    },
    'footings': <String, dynamic>{
      if (oldDepth != null) 'foundingDepth': oldDepth,
      'cover': 50,
      'fcu': 30,
      'fy': 400,
      'serviceRatio': 1.4,
      if (oldDensity != null) 'soilDensity': oldDensity,
      'concreteDensity': 25,
    },
    if (blockDepth != null)
      'geotech': <String, dynamic>{'foundingDepth': blockDepth},
  },
);

void main() {
  // The words on these screens are Arabic when the project is: the test
  // runs in Arabic so a finder built from tr() asks for the string the
  // screen actually prints, not the English fallback.
  setUp(() => useLanguageForSession('ar'));
  tearDown(clearLanguageOverride);
  // The ground block's own copy of the founding level. Nothing in `lib` writes
  // it, so it cannot be the current level of any project this app saved: it is
  // a level an older build left in the block, and left there it answers the
  // read order's second entry in silence. It is moved to the card at open, by
  // the same rule as the footings copies, and the block keeps none.
  Project opened(Map<String, Map<String, dynamic>> modules) =>
      Project.fromJson(<String, dynamic>{
        'schema': 1,
        'name': 'an older project',
        'modules': modules,
      });

  test('the ground block\'s level is moved to the card when the project is '
      'opened, and the block keeps none', () {
    final Project p = opened(<String, Map<String, dynamic>>{
      'geotech': <String, dynamic>{'foundingDepth': 2.2},
    });
    expect(p.modules[kGeotechModule]!.containsKey('foundingDepth'), isFalse,
        reason: 'the block still holds a second level');
    expect(p.maybeNumber(kSoilModule, kSoilFoundingDepthKey), 2.2);
    expect(foundingDepthOf(p).source, SoilSource.card);
  });

  test('the card\'s own level wins over the block\'s when a project has both',
      () {
    final Project p = opened(<String, Map<String, dynamic>>{
      'soil': <String, dynamic>{'foundingDepth': 1.5},
      'geotech': <String, dynamic>{'foundingDepth': 2.2},
    });
    expect(p.maybeNumber(kSoilModule, kSoilFoundingDepthKey), 1.5);
    expect(p.modules[kGeotechModule]!.containsKey('foundingDepth'), isFalse);
  });

  test('the founding level and the density are the soil card\'s, and the '
      'engine designs on them', () {
    // The defect, as a project: 1.5 m and 18 on the card, 2.0 m and 20 in the
    // keys the design used to read.
    final Project p = _project(
      cardDepth: 1.5,
      cardUnitWeight: 18,
      oldDepth: 2.0,
      oldDensity: 20,
    );

    expect(foundingDepthOf(p).value, 1.5);
    expect(foundingDepthOf(p).source, SoilSource.card);
    expect(soilDensityOf(p).value, 18);
    expect(soilDensityOf(p).source, SoilSource.card);
    expect(oldFieldNote(foundingDepthOf(p)), isNull,
        reason: 'the card\'s own key answered, so there is nothing to explain');

    // The one reader the screen, the 3D and the quantities board use.
    final FootingsConfig config = three_d.footingsConfigOf(p);
    expect(config.foundingDepth, 1.5,
        reason: 'the engine designed at the depth in the footings key while '
            'the soil card showed another');
    expect(config.soilDensity, 18,
        reason: 'the pad was weighed on a density the engineer could not see '
            'on the soil card');

    // The ground block reads the same level, so the layer the bearing pressure
    // is read at is the level the pads stand at.
    expect(geotechOf(p).foundingDepthM, 1.5);
  });

  test('a project saved before the move keeps its numbers, and says which old '
      'field they came from', () {
    final Project p = _project(oldDepth: 2.0, oldDensity: 20);

    expect(foundingDepthOf(p).value, 2.0);
    expect(foundingDepthOf(p).source, SoilSource.legacyFootings);
    expect(soilDensityOf(p).value, 20);
    expect(soilDensityOf(p).source, SoilSource.legacyFootings);

    expect(oldFieldNote(foundingDepthOf(p)),
        'from the footings field of an older project');
    expect(oldFieldNote(soilDensityOf(p)),
        'from the footings field of an older project',
        reason: 'a design on an old field must not read as a design on the '
            'card, and the two cards must say the same sentence');

    // And it still designs: an old project is not a project to be migrated by
    // hand before it works.
    expect(three_d.footingsConfigOf(p).foundingDepth, 2.0);
    expect(three_d.footingsConfigOf(p).soilDensity, 20);
  });

  test('the ground block answers for the level when the card holds none', () {
    final Project p = _project(blockDepth: 2.5);
    expect(foundingDepthOf(p).value, 2.5);
    expect(foundingDepthOf(p).source, SoilSource.groundBlock);
    expect(oldFieldNote(foundingDepthOf(p)),
        'from the ground block of an older project');
    expect(geotechOf(p).foundingDepthM, 2.5);
  });

  test('a write takes every older home of the number out', () {
    final Project p = _project(oldDepth: 2.0, blockDepth: 2.5, oldDensity: 20);

    setSoilNumber(p, kSoilFoundingDepthKey, 1.8);
    expect(p.maybeNumber(kSoilModule, kSoilFoundingDepthKey), 1.8);
    expect(p.maybeNumber(kLegacyFootingsModule, kLegacyFoundingDepthKey), isNull,
        reason: 'the project cannot carry the founding level twice');
    expect(p.maybeNumber(kGeotechModule, kGroundBlockFoundingDepthKey), isNull,
        reason: 'the block\'s record of the level goes with the write too, or '
            'an emptied card would bring the old level back');
    expect(foundingDepthOf(p).source, SoilSource.card);

    setSoilNumber(p, kSoilUnitWeightKey, 19);
    expect(p.maybeNumber(kSoilModule, kSoilUnitWeightKey), 19);
    expect(p.maybeNumber(kLegacyFootingsModule, kLegacySoilDensityKey), isNull);
  });

  test('an emptied card is a number withdrawn, not a zero', () {
    final Project p = _project(cardDepth: 1.5, cardUnitWeight: 18);
    setSoilNumber(p, kSoilFoundingDepthKey, null);
    setSoilNumber(p, kSoilUnitWeightKey, null);
    expect(foundingDepthOf(p).known, isFalse);
    expect(soilDensityOf(p).known, isFalse);
    expect(three_d.footingsConfigOf(p).foundingDepth, isNull);
    expect(three_d.footingsConfigOf(p).soilDensity, isNull);
  });

  test('the footings card\'s two fields write the soil card\'s keys', () {
    // The rule at the level of the list the card builds its inputs from. The
    // fields keep their place on the page; what must not come back is a second
    // key for the same number.
    final Map<String, String?> soilKeys = <String, String?>{
      for (final FootingField f in kFootingFields) f.key: f.soilKey,
    };
    expect(soilKeys['foundingDepth'], kSoilFoundingDepthKey);
    expect(soilKeys['soilDensity'], kSoilUnitWeightKey,
        reason: 'the footings card\'s soil density is the soil card\'s unit '
            'weight, in one key');
    expect(soilKeys['cover'], isNull);
    expect(soilKeys['concreteDensity'], isNull);
    expect(kFootingFields.map((FootingField f) => f.key),
        isNot(contains(kLegacyBearingKey)),
        reason: 'a qAllow field here is the second home the engine used to read');
  });

  testWidgets('the soil card shows an old project\'s number and says where it '
      'came from, and the footings page shows the same number',
      (WidgetTester tester) async {
    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project(oldDepth: 2.0, oldDensity: 20));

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

    expect(find.text('2'), findsOneWidget,
        reason: 'the founding level the design runs on is the number this card '
            'shows, even when it still lives in the older field');
    expect(find.text('20'), findsOneWidget);
    expect(find.text(tr('from the footings field of an older project')),
        findsNWidgets(2),
        reason: 'both rows say it, in the same words the footings card uses');
  });
}
