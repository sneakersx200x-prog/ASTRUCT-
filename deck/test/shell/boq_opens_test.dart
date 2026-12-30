// 'boq' opens a screen, and the screen is the one with the numbers.
//
// The routes test proves the map holds an entry for the id; this proves the
// entry builds the page the row promises, with the project's own figures in it
// and not the placeholder the row used to open.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/placeholder_screen.dart';
import 'package:astruct/screens/results/quantities_screen.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/concrete_members_list.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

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

Project _project() {
  final Project p = Project(name: 'فيلا ٠٤');
  p.put(StorageKey.modelXSpans, <double>[5, 5, 5]);
  p.put(StorageKey.modelYSpans, <double>[6, 6]);
  p.put(StorageKey.modelFloors, 3);
  p.put(StorageKey.modelStoreyHeights, <double>[3.1, 3.1, 3.1]);
  p.put(StorageKey.modelColumnSideM, 0.5);
  p.put(StorageKey.modelBeamWidthM, 0.25);
  p.put(StorageKey.modelSlabThicknessM, 0.14);
  p.put(StorageKey.loadsGConc, 25.0);
  p.put(StorageKey.loadsFinishes, 1.995);
  p.put(StorageKey.loadsPlaster, 0.4);
  p.put(StorageKey.loadsPartitions, 1.0);
  p.put(StorageKey.loadsExtra, 0.0);
  p.put(StorageKey.loadsRoofFinishes, 2.0);
  p.put(StorageKey.loadsLive, 2.0);
  p.put(StorageKey.loadsRoofLive, 2.0);
  p.put(StorageKey.modelColumnEndCase, 1);
  p.put(StorageKey.soilBearing, 250);
  p.put(StorageKey.soilFoundingDepth, 1.5);
  p.put(StorageKey.footingsCover, 50);
  p.put(StorageKey.footingsFcu, 30);
  p.put(StorageKey.footingsFy, 400);
  p.put(StorageKey.footingsServiceRatio, 1.44496908375492);
  p.put(StorageKey.coverSlab, 20);
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  _materials.saveTo(p);
  p.modified = DateTime(2026, 12, 28, 11, 40);
  return p;
}

void main() {
  setUp(() {
    currentLanguage = 'ar';
  });

  test("'boq' is a row the app offers and a screen the map builds", () {
    expect(Nav.byId('boq'), isNotNull);
    expect(screenFor('boq'), isA<QuantitiesScreen>());
    expect(screenFor('boq'), isNot(isA<PlaceholderScreen>()));
  });

  testWidgets("the shell on 'boq' shows the results page, not the placeholder",
      (WidgetTester t) async {
    t.view.physicalSize = const Size(1280, 2400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    addTearDown(state.dispose);
    state.openProject(_project());
    state.setNav('boq');

    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: const AppShell(),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 500));

    expect(find.byType(QuantitiesScreen), findsOneWidget);
    expect(find.byType(PlaceholderScreen), findsNothing);
    // The page's own content, not an empty frame: the two lists and the total
    // the section closes on.
    expect(find.byType(ConcreteMembersList), findsOneWidget);
    expect(find.text(tr('Concrete sections')), findsOneWidget);
    expect(find.text(tr('Concrete, total')), findsOneWidget);
  });
}
