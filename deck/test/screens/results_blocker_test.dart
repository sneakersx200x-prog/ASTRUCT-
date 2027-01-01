// A bill with lines that have no number says what to enter, not how big the
// hole is.
//
// Two pages carry the sentence: the results board's amber pill names the one
// cause holding back the most lines, and the footings page says under the
// bearing pressure what that one missing number costs in the bill. Both read
// the same helper, so the two cannot say different numbers about one project.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/soil_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/bill_blockers.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/screens/results/quantities_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};

  @override
  String get path => '(memory)';
  @override
  Future<void> delete(String name) async => held.remove(name);
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async => held[name] = contents;
}

const MixInputs _mix = MixInputs(
  fcuMpa: 30,
  slump: SlumpClass.s50to100,
  maxAggregateMm: 20,
  stdDeviationMpa: 5,
  sandPercent: 40,
  minCementKgM3: 300,
  sgCement: 3.15,
  sgSand: 2.65,
  sgGravel: 2.7,
  sandBulkKgM3: 1600,
  gravelBulkKgM3: 1500,
  airPercent: 2,
  k: 1.64,
  maxWaterCement: 0.5,
  admixturePercent: 0,
);

const MaterialInputs _materials = MaterialInputs(
  openingsPercent: 12,
  externalBrick: BrickType.red25x12x6,
  internalBrick: BrickType.red25x12x6,
  brickWastePercent: 5,
  externalThicknessMm: 250,
  internalThicknessMm: 120,
  wallHeightM: 3.0,
  internalWallLengthPerM2: 0.45,
  plasterThicknessMm: 15,
  floorMortarThicknessMm: 50,
  sandFillThicknessMm: 100,
  masonryMortar: MortarMix.oneToFour,
  plasterMortar: MortarMix.oneToThree,
  mix: _mix,
);

Project _project({double? qAllow}) {
  final Project p = Project(name: 'grid');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  p.setValue('soil', 'foundingDepth', 1.5);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  p.setValue('footings', 'serviceRatio', 1.44496908375492);
  if (qAllow != null) p.setValue('soil', 'bearing', qAllow);
  p.setValue('cover', 'slab', 20);
  p.setValue('cover', 'crackSection', 'first');
  // The column's own cover, a different cell from the slab's above:
  // `columnsConfigOf` reads `cover/column`, and without it every column is
  // refused and the footing set is empty.
  p.setValue('cover', 'column', 25);
  p.setValue('cover', 'beam', 25);
  p.setValue('model', 'braceConditions', true);
  p.setValue('model', 'columnBraceX', 1);
  p.setValue('model', 'columnBraceY', 1);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  _materials.saveTo(p);
  return p;
}

QuantityBoard _board(Project p) {
  final AppState app = AppState(
    isAr: true,
    themeMode: ThemeMode.light,
    webFonts: false,
    store: ProjectStore(files: _MemoryFiles()),
  );
  app.openProject(p);
  final QuantityBoard board = ProjectReading.read(
    project: p,
    model: app.model!,
  ).board!;
  app.dispose();
  return board;
}

void main() {
  setUp(() => currentLanguage = 'ar');

  test('the footings clause holds back seven lines, and it is the big one', () {
    final QuantityBoard board = _board(_project());
    expect(footingBlockedLines(board), 7);
    final BillBlocker? blocker = biggestBlockerOf(
      board: board,
      columnsDesigned: true,
      bearingEntered: false,
    );
    expect(blocker, isNotNull);
    expect(blocker!.lines, 7);
    // The cause is the engine's sentence, and the board prints its first
    // clause: what is missing, before the sentence says where it is read
    // from. This page is Arabic (setUp), so the English key never matches.
    expect(blocker.cause,
        tr('the allowable bearing pressure is not entered: it is read from the soil report, and no indicative table is filled in for it').split(':').first.trim());
  });

  test('a clause this file does not know is not counted, and is not invented',
      () {
    expect(reasonClause('no footing has been designed, so it has no sides to form'),
        'no footing has been designed');
    expect(
      reasonClause('no footing has been designed: the columns it stands on have no design yet, or the bearing pressure is not entered'),
      'no footing has been designed',
    );
    expect(
      biggestBlockerOf(
        board: null,
        columnsDesigned: true,
        bearingEntered: true,
      ),
      isNull,
    );
  });

  testWidgets('the board names the cause, not the size of the hole',
      (WidgetTester t) async {
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    state.openProject(_project());
    addTearDown(state.dispose);
    t.view.physicalSize = const Size(390, 2600);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      AppScope(
        state: state,
        child: Builder(
          builder: (BuildContext context) {
            final AppState s = AppScope.of(context);
            return MaterialApp(
              theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
              builder: (BuildContext c, Widget? child) => Directionality(
                textDirection: TextDirection.rtl,
                child: child ?? const SizedBox.shrink(),
              ),
              home: const Scaffold(body: SafeArea(child: QuantitiesScreen())),
            );
          },
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));

    // ignore: avoid_print
    expect(
      find.textContaining(tr('the allowable bearing pressure is not entered: it is read from the soil report, and no indicative table is filled in for it')
          .split(':')
          .first
          .trim()),
      findsWidgets,
      reason: 'the pill must name the cause',
    );
    expect(
      find.textContaining(trf('the biggest reason: {0} — it holds back {1} lines',
          <String>[
            tr('the allowable bearing pressure is not entered: it is read from the soil report, and no indicative table is filled in for it')
                .split(':')
                .first
                .trim(),
            '7',
          ])),
      findsOneWidget,
    );
  });

  testWidgets('the footings page says what the missing bearing pressure costs',
      (WidgetTester t) async {
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    state.openProject(_project());
    addTearDown(state.dispose);
    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          home: const Scaffold(body: FootingsScreen()),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));

    expect(
      find.text(trf(
        'without it the footings are not designed, and {0} lines of the bill stay without a number',
        <String>['7'],
      )),
      findsOneWidget,
    );

    // Once the number is entered the sentence goes: it described a state, and
    // the state is over. It is entered where it lives - the soil card - and
    // this page reads it: the page has no field of its own for it.
    state.writeValue(kSoilModule, kSoilBearingKey, 250);
    await t.pump(const Duration(milliseconds: 200));
    expect(
      find.textContaining(tr('without it the footings are not designed')),
      findsNothing,
    );
  });
}
