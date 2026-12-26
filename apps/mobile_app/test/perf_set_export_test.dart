// waits on: todo-01MAT5Z8NDH0N1C849R6617NS4 - «تصدير السِت بياخد ٢٢.٤ ثانية»:
// the numbers these tests time are the ones that todo is bringing down.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/footings_project.dart';
import 'package:astruct/punching_engine.dart';
import 'package:astruct/report/doc_l10n.dart';
import 'package:astruct/report/set_from_model.dart';
import 'package:astruct/report/set_pdf.dart';
import 'package:astruct/schedule_engine.dart';
import 'package:astruct/wall_engine.dart';
import 'package:astruct/walls_screen.dart';

import 'engine_fixtures.dart';
import 'fixtures/his_project.dart';
import 'schedule_materials_fixture.dart';
import 'wall_fixture.dart';

// What a set export costs, stage by stage, printed on every run.
//
// The number that started this: an export took 22.4 s on his phone, and the one
// convergeColumns call inside it was 31 s on its own. That was measured on one
// machine, by one person, once - and a number like that is stale the moment the
// code moves. This test prints the same numbers on the machine that runs the
// suite, so the next change that costs a second shows up in a log instead of in
// his hand.
//
// It fails on nothing but a set that cannot be built. A test that went red on a
// wall-clock threshold would go red on a loaded runner and teach everyone to
// ignore it, which is worse than no test: the stage times are the product here,
// and the assertion is only that the export produced its sheets.

/// The set the export screen builds, with a clock on each stage.
Future<void> _measure(String label, BuildingModel model) async {
  const punch = PunchInput(
    columnType: 1,
    aMm: 300,
    bMm: 500,
    dMm: 200,
    qupKn: 400,
    qKn: 300,
    momentKnm: 50,
  );
  final stages = <String, int>{};
  final clock = Stopwatch()..start();
  final SetPdfReport set = setForModel(
    model,
    lang: DocLang.english,
    projectName: 'His building',
    revision: 'A',
    date: DateTime(2026, 12, 27),
    isDemo: false,
    walls: designWalls(demoWalls, demoWallConfig),
    schedule: scheduleForModel(model),
    punching: punch.design(const PunchConfig(fcu: 30))!,
    slab: const SlabSettings(fcu: 30, fy: 400, cover: 20, barDiameter: 10),
    stageMs: stages,
  );
  final dataMs = clock.elapsedMilliseconds;

  // The pages themselves: laying the set out is a second pass over the same
  // members, and it is what the file on his phone is made of.
  final pdfClock = Stopwatch()..start();
  await set.build();
  final pdfMs = pdfClock.elapsedMilliseconds;

  final named = stages.values.fold<int>(0, (a, b) => a + b);
  // ignore: avoid_print
  print(
    'SET EXPORT [$label]: total ${dataMs + pdfMs} ms = '
    'data $dataMs ms (slabs ${stages['slabs'] ?? 0}, '
    'columns ${stages['columns'] ?? 0}, beams ${stages['beams'] ?? 0}, '
    'bill+footings ${stages['bill and footings'] ?? 0}, '
    'sheets ${stages['sheets'] ?? 0}, '
    'unaccounted ${dataMs - named}) + pdf $pdfMs ms; '
    '${set.members.length} members, ${set.sheetCount} sheets',
  );
  expect(
    set.members,
    isNotEmpty,
    reason: '$label: an export with no members is not a set',
  );
}

void main() {
  // The set is laid out through the asset bundle, which needs the binding: a
  // plain `test` with no widget pump has none, and ReportFonts.load throws
  // without it.
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FootingsProject.resetShared();
    installFixtureProject();
    projectWithMaterials();
  });
  tearDown(clearFixtureProject);

  test('the set export of the demo building, timed stage by stage', () async {
    // The demo building is the model every other export test uses, so this line
    // is comparable with them and cannot be the odd one out.
    await _measure('demo building', BuildingModel());
  });

  test('the set export of his building, timed stage by stage', () async {
    // His grid, his loads, his storeys: the export that hung on his phone.
    await _measure('his building', hisProject().model);
  });
}
