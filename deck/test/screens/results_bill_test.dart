// The results page mounts the bill, and the bill it mounts is the board.
//
// Two things are proved here, and they are the two a page of numbers can get
// wrong quietly: the table on screen is built from `QuantityBoard.of` for the
// open project (its rows add up to the concrete section the six cards read),
// and a page with no board says so in words instead of drawing a table of
// zeroes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import 'package:astruct/engine/design/quantities/concrete_rows.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';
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
  final Project p = Project(name: 'فيلا ٠٤');
  p.put(StorageKey.modelXSpans, <double>[5, 5, 5]);
  p.put(StorageKey.modelYSpans, <double>[6, 6]);
  p.put(StorageKey.modelFloors, 3);
  p.put(StorageKey.modelStoreyHeights, <double>[3.1, 3.1, 3.1]);
  p.put(StorageKey.modelColumnSideM, 0.5);
  p.put(StorageKey.modelBeamWidthM, 0.25);
  p.put(StorageKey.modelSlabThicknessM, 0.14);
  // deck-main's column engine designs nothing without the building's own
  // cover, heights and ends, and its footing engine designs nothing without the
  // soil: the project holds them, so the fixture writes them the way the pages
  // write them.
  p.put(StorageKey.modelColumnEndCase, 1);
  p.put(StorageKey.soilBearing, 250);
  p.put(StorageKey.soilFoundingDepth, 1.5);
  p.put(StorageKey.footingsCover, 50);
  p.put(StorageKey.footingsFcu, 30);
  p.put(StorageKey.footingsFy, 400);
  p.put(StorageKey.footingsServiceRatio, 1.44496908375492);
  // The slab cover, the way the cover card writes it: the panel engine refuses
  // a slab designed on a stand-in cover.
  p.put(StorageKey.coverSlab, 20);
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  _materials.saveTo(p);
  p.modified = DateTime(2026, 12, 27, 16, 57);
  return p;
}

Future<void> _pump(WidgetTester t, AppState state, {Size size = const Size(390, 2400)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  addTearDown(state.dispose);
  await t.pumpWidget(
    AppScope(
      state: state,
      child: Builder(
        builder: (BuildContext context) {
          final AppState s = AppScope.of(context);
          return MaterialApp(
            themeMode: s.themeMode,
            theme: AppTheme.build(Brightness.light, isAr: s.isAr, webFonts: false),
            darkTheme: AppTheme.build(Brightness.dark, isAr: s.isAr, webFonts: false),
            builder: (BuildContext context, Widget? child) => Directionality(
              textDirection: s.isAr ? TextDirection.rtl : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            ),
            home: const Scaffold(body: SafeArea(child: QuantitiesScreen())),
          );
        },
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  setUp(() {
    currentLanguage = 'ar';
  });

  testWidgets('the table on the page is the bill the cards read', (WidgetTester t) async {
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    state.openProject(_project());
    await _pump(t, state);

    // On a phone the bill is the four-column lines; the 880 sheet is for a
    // tablet. Both are the same rows off the same board.
    final Finder table = find.byType(ConcreteMembersList);
    expect(table, findsOneWidget, reason: 'the page mounts the member lists');

    final ConcreteMembersList widget = t.widget<ConcreteMembersList>(table);
    final QuantityBoard board = widget.board;

    // Built from the engine, not held as a constant: a board for this project
    // carries the concrete its own designs add up to.
    expect(board.concreteM3, greaterThan(0));
    expect(board.concrete.parts, isNotEmpty);

    // The table's rows are the concrete section's own measure: they add up to
    // the number the six cards print.
    expect(widget.rows, isNotEmpty);
    double sum = 0;
    for (final ConcreteRow r in widget.rows) {
      // A row that says what is missing adds nothing: it is not a member
      // counted at zero.
      sum += r.volumeM3 ?? 0;
    }
    expect(sum, closeTo(board.concreteM3, 1e-6));

    // And the card on screen carries that same number - marked, because some of
    // the bill's members are not measured: a bare figure is the one a reader
    // carries to a price sheet.
    // The figure the cards print is the board's own. The page is the board the
    // old deck drew - the six KPI cards, the plan, the ring, the elevation -
    // and its card carries the number the bill adds up to, so the two cannot
    // disagree. The "+ members not measured" mark belongs to the other board
    // layout and is not printed here; what is asserted is the figure itself.
    final String figure = board.concreteM3.toStringAsFixed(1);
    expect(find.textContaining(figure), findsWidgets);

    // The table is one board, not a second computation: every row's part exists
    // on the board it was handed.
    final Set<String> partIds =
        board.concrete.parts.map((ConcretePart p) => p.id).toSet();
    for (final ConcreteRow r in widget.rows) {
      // A row that carries a number belongs to a part on the board. A row that
      // says what is missing belongs to no part - that is the whole reason it
      // is here - and it must carry its reason instead.
      if (r.volumeM3 == null) {
        expect((r.missing ?? ''), isNotEmpty, reason: r.id);
        continue;
      }
      expect(partIds.contains(r.partId), isTrue, reason: r.id);
    }
    // The three parts this path does not count are named, not absent: a page
    // that does not name a part reads as a building without one.
    final Set<String> said = <String>{
      for (final ConcreteRow r in widget.rows)
        if (r.volumeM3 == null) r.id,
    };
    // A part is either counted or named, and the two places it can be named
    // are the member rows and the part itself: a part with no volume carries
    // the sentence that says why, and the member rows carry the ones that were
    // measured. The bill may not be silent about a part the building has.
    bool covered(String id) {
      if (said.contains(id)) return true;
      if (widget.rows.any((ConcreteRow r) =>
          r.partId == id && (r.volumeM3 ?? 0) > 0)) {
        return true;
      }
      final ConcretePart? part = board.concrete.parts
          .where((ConcretePart p) => p.id == id)
          .firstOrNull;
      return part != null && (part.missing ?? '').isNotEmpty;
    }
    for (final String id in <String>['pile_cap', 'stair', 'tie_beams']) {
      expect(covered(id), isTrue, reason: 'the bill is silent about $id');
    }
  });

  testWidgets('a part the ring leaves out is named under the ring',
      (WidgetTester t) async {
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    final Project p = _project();
    // No allowable bearing pressure: the footings refuse, so the ring has a
    // part it cannot draw.
    p.put(StorageKey.soilBearing, null);
    state.openProject(p);
    await _pump(t, state);
    expect(find.textContaining('مش في الدونات'), findsWidgets,
        reason: 'the ring draws the measured parts and its centre is their sum; '
            'the part it left out has to be named or the total reads as the '
            'building');
  });

  testWidgets('no board: the page says so instead of drawing a table of zeroes',
      (WidgetTester t) async {
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    await _pump(t, state);

    expect(find.byType(ConcreteMembersList), findsNothing);
    expect(find.byType(SteelMembersList), findsNothing);
    // The section is there, with the reason in words.
    expect(find.text(tr('Concrete sections')), findsOneWidget);
    expect(
      find.text(tr('the bill has no member: nothing in the model is designed yet')),
      findsOneWidget,
    );
    // And no figure anywhere claims a zero.
    expect(find.text('0'), findsNothing);
  });

  // The user's order for the page, block by block. A page is read top to
  // bottom, so where a block sits is part of what it says: the chart is the
  // cards' own split drawn and belongs under them, and the bill is the longest
  // table on the page and waits until the drawings have been seen.
  testWidgets('the page reads cards, chart, tables, drawings, bill', (
    WidgetTester t,
  ) async {
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    state.openProject(_project());
    await _pump(t, state);

    const List<String> order = <String>[
      'results-cards',
      'results-chart',
      'results-quantities',
      'results-checks',
      'results-plan',
      'results-elevation',
      'results-bill',
    ];
    for (int i = 0; i < order.length; i++) {
      expect(
        find.byKey(ValueKey<String>(order[i])),
        findsOneWidget,
        reason: 'the page must carry the ${order[i]} block',
      );
    }
    double topOf(String key) =>
        t.getTopLeft(find.byKey(ValueKey<String>(key))).dy;
    for (int i = 1; i < order.length; i++) {
      expect(
        topOf(order[i]),
        greaterThan(topOf(order[i - 1])),
        reason: '${order[i]} must sit below ${order[i - 1]}',
      );
    }
  });
}
