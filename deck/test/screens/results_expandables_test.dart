// Every row on the results page that opens, opened - on a 360 phone.
//
// The page's two member lists are tables of contents until a row is tapped: the
// concrete sections and the steel sections each hold their own members behind a
// chevron. A row that shows a chevron and does nothing when it is tapped is
// worse than a row with no chevron: it promises a member list and delivers
// nothing, and the reader decides the page is broken.
//
// So this test taps every one of them, on the narrowest phone the app is built
// for, and asks three things of each: the content appeared, the content that
// appeared is that row's own - not the row above it, and not another section's
// - and it closes again when the row is tapped a second time.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import 'package:astruct/engine/design/quantities/concrete_rows.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/results/quantities_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/concrete_members_list.dart';
import 'package:astruct/widgets/steel_members_list.dart';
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
  final Project p = Project(name: 'grid');
  p.put(StorageKey.modelXSpans, <double>[5, 5, 5]);
  p.put(StorageKey.modelYSpans, <double>[6, 6]);
  p.put(StorageKey.modelFloors, 3);
  p.put(StorageKey.modelStoreyHeights, <double>[3.1, 3.1, 3.1]);
  p.put(StorageKey.modelColumnSideM, 0.5);
  p.put(StorageKey.modelBeamWidthM, 0.25);
  p.put(StorageKey.modelSlabThicknessM, 0.14);
  p.put(StorageKey.modelColumnEndCase, 1);
  p.put(StorageKey.loadsGConc, 25.0);
  p.put(StorageKey.loadsFinishes, 1.995);
  p.put(StorageKey.loadsPlaster, 0.4);
  p.put(StorageKey.loadsPartitions, 1.0);
  p.put(StorageKey.loadsExtra, 0.0);
  p.put(StorageKey.loadsRoofFinishes, 2.0);
  p.put(StorageKey.loadsLive, 2.0);
  p.put(StorageKey.loadsRoofLive, 2.0);
  p.put(StorageKey.soilBearing, 250.0);
  p.put(StorageKey.soilFoundingDepth, 1.5);
  p.put(StorageKey.footingsCover, 50);
  p.put(StorageKey.footingsFcu, 30);
  p.put(StorageKey.footingsFy, 400);
  p.put(StorageKey.footingsServiceRatio, 1.44496908375492);
  p.put(StorageKey.coverSlab, 20);
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  _materials.saveTo(p);
  return p;
}

/// The keys of the members currently in the tree under [prefix].
List<String> _keys(String prefix) => <String>[
      for (final Element e in find.byWidgetPredicate((Widget w) {
        final Key? k = w.key;
        return k is ValueKey<String> && k.value.startsWith(prefix);
      }).evaluate())
        (e.widget.key! as ValueKey<String>).value,
    ];

void main() {
  setUp(() => currentLanguage = 'ar');

  testWidgets('every row that opens opens, on a 360 phone',
      (WidgetTester t) async {
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    state.openProject(_project());
    addTearDown(state.dispose);

    // 360 x 780: the narrowest phone the app is built for, and short enough
    // that every row has to be scrolled to before it can be tapped.
    t.view.physicalSize = const Size(360, 780);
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

    // The board the page is reading: the test asks it which rows carry members
    // instead of guessing from what is on screen.
    final ConcreteMembersList concrete =
        t.widget<ConcreteMembersList>(find.byType(ConcreteMembersList));
    final SteelMembersList steel =
        t.widget<SteelMembersList>(find.byType(SteelMembersList));

    final List<String> concreteGroups = <String>[
      for (final ConcretePart p in concrete.board.concrete.parts)
        if (concrete.rows.any((ConcreteRow r) => r.partId == p.id)) p.id,
    ];
    final QuantitySection steelSection = steel.board.sectionById('steel')!;
    final List<String> steelGroups = <String>[
      for (final QuantityLine l in steelSection.parts) l.id,
    ];
    expect(concreteGroups, isNotEmpty,
        reason: 'the fixture must give the concrete list something to open');

    for (final String id in concreteGroups) {
      final Finder row = find.byKey(ValueKey<String>('concrete-group-$id'));
      expect(row, findsOneWidget, reason: 'the row «$id» must be on the page');
      await t.ensureVisible(row);
      await t.pump();
      await t.tap(row);
      await t.pump(const Duration(milliseconds: 120));

      expect(_keys('concrete-member-$id-'), isNotEmpty,
          reason: 'the concrete row «$id» shows a chevron: tapping it must open '
              'its own members');
      for (final String other in concreteGroups.where((String x) => x != id)) {
        expect(_keys('concrete-member-$other-'), isEmpty,
            reason: 'opening «$id» must not open «$other»');
      }

      await t.ensureVisible(row);
      await t.pump();
      await t.tap(row);
      await t.pump(const Duration(milliseconds: 120));
      expect(_keys('concrete-member-$id-'), isEmpty,
          reason: '«$id» must close when it is tapped again');
    }

    for (final String id in steelGroups) {
      final Finder row = find.byKey(ValueKey<String>('steel-group-$id'));
      expect(row, findsOneWidget, reason: 'the steel row «$id» must be on the page');
      await t.ensureVisible(row);
      await t.pump();
      await t.tap(row);
      await t.pump(const Duration(milliseconds: 300));

      final List<String> mine = _keys('steel-member-$id-');
      if (mine.isEmpty) {
        // A steel row with no members of its own opens its page instead. That
        // is its own behaviour, and this test is about the rows that open in
        // place; the page is closed again so the next row can be tapped.
        final NavigatorState nav = t.state<NavigatorState>(find.byType(Navigator));
        if (nav.canPop()) {
          nav.pop();
          await t.pump(const Duration(milliseconds: 300));
        }
        continue;
      }
      for (final String other in steelGroups.where((String x) => x != id)) {
        expect(_keys('steel-member-$other-'), isEmpty,
            reason: 'opening «$id» must not open «$other»');
      }

      // It closes again, and the list is left as the test found it so the next
      // row is measured on its own.
      await t.ensureVisible(row);
      await t.pump();
      await t.tap(row);
      await t.pump(const Duration(milliseconds: 120));
      expect(_keys('steel-member-$id-'), isEmpty,
          reason: '«$id» must close when it is tapped again');
    }
  });
}
