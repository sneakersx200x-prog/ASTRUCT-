// The bill of a project with drawn walls: a masonry section, one line per wall,
// and the door taken out of the wall it is in.
//
//   flutter test test/screens/boq_masonry_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/screens/results/quantities_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/concrete_members_list.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Future<void> _fonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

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
  Future<void> write(String name, String contents) async =>
      held[name] = contents;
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
  final Project p = Project(name: 'شقة ٠٤');
  p.put(StorageKey.modelXSpans, <double>[5, 5, 5]);
  p.put(StorageKey.modelYSpans, <double>[6, 6]);
  p.put(StorageKey.modelFloors, 2);
  p.put(StorageKey.modelStoreyHeights, <double>[3.1, 3.1]);
  p.put(StorageKey.modelColumnSideM, 0.5);
  p.put(StorageKey.modelBeamWidthM, 0.25);
  p.put(StorageKey.modelSlabThicknessM, 0.14);
  p.put(StorageKey.modelColumnEndCase, 1);
  p.put(StorageKey.footingsQAllow, 250);
  p.put(StorageKey.footingsFoundingDepth, 1.5);
  p.put(StorageKey.footingsCover, 50);
  p.put(StorageKey.footingsFcu, 30);
  p.put(StorageKey.footingsFy, 400);
  p.put(StorageKey.footingsServiceRatio, 1.44496908375492);
  p.put(StorageKey.coverSlab, 20);
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  _materials.saveTo(p);

  // A room 6 x 5 m, four walls, and one door 1.40 m wide in the south wall.
  p.setValue(kWallModule, kWallRowsKey, <Map<String, dynamic>>[
    wallRow(id: 'W1', a: const Offset(0, 0), b: const Offset(6, 0), heightMm: 3100),
    wallRow(id: 'W2', a: const Offset(6, 0), b: const Offset(6, 5), heightMm: 3100),
    wallRow(id: 'W3', a: const Offset(6, 5), b: const Offset(0, 5), heightMm: 3100),
    wallRow(id: 'W4', a: const Offset(0, 5), b: const Offset(0, 0), heightMm: 3100),
  ]);
  p.setValue(kWallModule, kOpeningRowsKey, <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'D1',
      'wallId': 'W1',
      'from': 2.0,
      'width': 1.4,
      'height': 2.1,
      'sill': 0,
      'kind': 'door',
    },
  ]);
  p.modified = DateTime(2026, 12, 29, 22, 40);
  return p;
}

void main() {
  setUpAll(_fonts);

  testWidgets('the bill carries the drawn walls as a masonry section', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.dark,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const Scaffold(body: SafeArea(child: QuantitiesScreen())),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    final ConcreteMembersList list =
        tester.widget<ConcreteMembersList>(find.byType(ConcreteMembersList));
    final QuantityBoard board = list.board;
    final QuantitySection? masonry = board.sections
        .where((QuantitySection s) => s.id == 'masonry')
        .firstOrNull;
    expect(masonry, isNotNull, reason: 'the drawn walls never reached the bill');
    final QuantityLine total =
        masonry!.lines.firstWhere((QuantityLine l) => l.isTotal);
    // The four walls are 22 m long in all, 3.1 m high, less one door of
    // 1.40 x 2.10. The number is the walls', not a percentage of them.
    expect(total.amount, closeTo(22 * 3.1 - 1.4 * 2.1, 1e-6));
    // ignore: avoid_print
    print('masonry lines=${masonry.lines.length} total=${total.amount}');

    // The page is long; the picture is the masonry section itself, scrolled
    // to, so the numbers in it can be read.
    await tester.scrollUntilVisible(
      find.text(tr('MASONRY')),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -80));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(QuantitiesScreen),
      matchesGoldenFile('goldens/boq_masonry_360.png'),
    );
    clearLanguageOverride();
  });
}
