// Every element the design reaches must reach the plate.
//
// The bridge that turns the engine's element schedules into the general bar
// schedule's rows read three of the eight elements for a long time - columns,
// beams and slabs - while walls, footings, the stair, pile caps and combined
// footings had a schedule each and nothing that printed it. A table missing an
// element does not look broken: it looks like a building with fewer bars, and
// the man who counts off it counts what is on it.
//
// So each kind is checked here the way it will be checked on site: the plate is
// built, and the mark the design made is looked for in the words the plate
// printed. A row in a list is not evidence that anything reached the paper.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';

/// The project the reference building is designed on, with the wall inputs a
/// wall design needs. They are entered here rather than defaulted, because the
/// app refuses a wall on a coefficient nobody entered - which is the right
/// answer, and the reason a building with walls and no wall rows is not
/// necessarily a bridge that forgot them.
Project _projectWithWalls() {
  final Project p = referenceProject();
  p.setValue('walls', 'ka', 1.0);
  p.setValue('walls', 'cbd', 1.0);
  p.setValue('walls', 'verticalBarMm', 12.0);
  p.setValue('walls', 'verticalSpacingMm', 200.0);
  p.setValue('walls', 'horizontalBarMm', 10.0);
  p.setValue('walls', 'horizontalSpacingMm', 200.0);
  p.setValue('walls', 'rhoPct', 0.5);
  return p;
}

/// The reference building, with one wall standing on the grid line the plan
/// editor would have put it on.
BuildingModel _building(Project p) => referenceBuilding(
      p,
      walls: const <WallNode>[
        WallNode(
          id: 'W1',
          x0: 0,
          y0: 0,
          x1: 5,
          y1: 0,
          thicknessM: 0.20,
          heightM: 3.0,
        ),
      ],
    );

void main() {
  final Project project = _projectWithWalls();
  final BuildingModel model = _building(project);
  final List<String> refusals = <String>[];
  final List<BarRow> rows = barRowsForModel(model, project, refusals: refusals);

  /// Every word the plate prints, across every page it runs to.
  final List<String> printed = <String>[
    for (final PlateView v in GeneralSchedulePlate(rows: rows).viewsAt(1))
      ...v.view.entities.whereType<Txt>().map((Txt t) => t.text),
  ];

  bool onPlate(String mark) => printed.contains(mark);

  BarRow firstRowOf(String element) =>
      rows.firstWhere((BarRow r) => r.element == element);

  test('a column bar is on the plate', () {
    final BarRow r = rows.firstWhere(
      (BarRow r) => r.element == 'C1-G1' && r.mark.endsWith('-M'),
    );
    expect(onPlate(r.mark), isTrue, reason: '${r.mark} not in the plate');
  });

  test('a beam bar is on the plate', () {
    final BarRow r = rows.firstWhere((BarRow r) => r.element.startsWith('X'));
    expect(onPlate(r.mark), isTrue, reason: '${r.mark} not in the plate');
  });

  test('a slab bar is on the plate', () {
    final BarRow r = rows.firstWhere((BarRow r) => r.element.startsWith('S'));
    expect(onPlate(r.mark), isTrue, reason: '${r.mark} not in the plate');
  });

  test('a wall bar is on the plate, and the wall was designed', () {
    // The wall's rows are the engine's own: the vertical bar and the horizontal
    // one, each face. A project that entered every input the design reads gets
    // both, and the schedule prints the diameter and the spacing the design
    // chose, not the ones the project entered.
    final List<BarRow> wall = rows
        .where((BarRow r) => r.element == 'W1')
        .toList(growable: false);
    expect(wall.length, 2, reason: 'one row per direction, each face');
    expect(wall.map((BarRow r) => r.mark).toList(), <String>['W1-V', 'W1-H']);
    for (final BarRow r in wall) {
      expect(onPlate(r.mark), isTrue, reason: '${r.mark} not in the plate');
      expect(r.count, greaterThan(0));
    }
  });

  test('a footing bar is on the plate', () {
    // The pad's bars carry the pad's code as their mark stem: bottom both ways
    // and the dowels. The element column says the column's group, which is the
    // name the design gave the pad, so the mark is what tells them apart.
    bool isPad(BarRow r) =>
        r.mark.endsWith('-B') || r.mark.endsWith('-L') || r.mark.endsWith('-D');
    final List<BarRow> pad = rows.where(isPad).toList(growable: false);
    expect(
      pad.length,
      greaterThanOrEqualTo(3),
      reason: 'twelve pads, three rows each',
    );
    // The pad's rows say the pad, not the column it carries: a schedule whose
    // ELEMENT column reads C1-G1 for a column bar and for a pad bar is a
    // schedule nobody can count by element on site.
    expect(
      pad.every((BarRow r) => RegExp(r'^F\d+$').hasMatch(r.element)),
      isTrue,
      reason: pad.map((BarRow r) => r.element).toSet().join(','),
    );
    expect(
      rows.where((BarRow r) => r.mark.endsWith('-M')).map((BarRow r) => r.element),
      isNot(contains(pad.first.element)),
    );
    for (final BarRow r in pad.take(3)) {
      expect(onPlate(r.mark), isTrue, reason: '${r.mark} not in the plate');
    }
  });

  test('the stair is on the plate with the reason it has no count', () {
    // This project enters no storey height, so the stair's space refuses it.
    // The row stays and the count cell prints a dash: dropping the row was the
    // bug, because the schedule then said the building had no stair. The reason
    // is the engine's own words, and it goes out with the sheet as a refusal
    // carrying the row's mark - a reader who sees the dash finds the sentence.
    final BarRow stair = firstRowOf('ST1');
    expect(stair.isCounted, isFalse);
    expect(stair.uncounted, isNotNull);
    expect(stair.count, 0);
    expect(onPlate(stair.mark), isTrue, reason: 'not on the plate');
    expect(
      refusals.any((String r) => r.startsWith('${stair.mark}:')),
      isTrue,
      reason: refusals.join('\n'),
    );
    // And the sentence is on the sheet, under the table, by the mark: the row
    // prints a dash and a reader who sees it finds the reason there.
    final BridgeResult built = const PlateBridge().generalScheduleSheet(
      rows: rows,
      sheetNo: 'S-12',
      project: referenceProject().name,
    );
    expect(built.plates, isNotEmpty);
    expect(
      built.plates
          .expand((BridgePlate p) => p.notes)
          .any((String n) => n.contains(stair.mark) && n.contains('not counted')),
      isTrue,
    );
    // The dash is what the paper says in the count column, so a reader is not
    // left to read a zero as a bar nobody needs.
    expect(printed.where((String t) => t == '-'), isNotEmpty);
  });

  test('an empty wall set prints its truthful absence row', () {
    final BuildingModel noWalls = referenceBuilding(
      project,
      walls: const <WallNode>[],
    );
    final List<BarRow> noWallRows = barRowsForModel(noWalls, project);
    final List<String> page = <String>[
      for (final PlateView v in GeneralSchedulePlate(
        rows: noWallRows,
      ).viewsAt(1))
        ...v.view.entities.whereType<Txt>().map((Txt t) => t.text),
    ];
    expect(page, contains('W—01'));
    final BridgeResult schedule = const PlateBridge().generalScheduleSheet(
        project: referenceProject().name,
      rows: noWallRows,
      sheetNo: 'S-12',
    );
    expect(
      schedule.plates
          .expand((BridgePlate p) => p.notes)
          .any(
            (String note) =>
                note.contains('W—01') && note.contains('there are no walls'),
          ),
      isTrue,
    );
  });

  test('a saved manual pile cap without grades prints its refusal row', () {
    final Project manualCap = _projectWithWalls();
    manualCap.setValue('pileCap', 'pileCount', 3);
    final List<BarRow> capRows = barRowsForModel(
      _building(manualCap),
      manualCap,
    );
    final BarRow refusal = capRows.singleWhere(
      (BarRow row) => row.mark == 'PC-M-01',
    );
    expect(refusal.isCounted, isFalse);
    final BridgeResult schedule = const PlateBridge().generalScheduleSheet(
        project: referenceProject().name,
      rows: capRows,
      sheetNo: 'S-12',
    );
    expect(
      schedule.plates
          .expand((BridgePlate p) => p.notes)
          .any(
            (String note) =>
                note.contains('PC-M-01') &&
                note.contains('concrete grade') &&
                note.contains('not counted'),
          ),
      isTrue,
    );
  });


  test('a combined footing the project holds is in the schedule, with a number', () {
    // The eighth type. A combined footing is not in the building model: a man
    // designs it on its own page and the project keeps it, so the bridge has to
    // read it from the project. It did not, and a project could design a
    // combined footing, print its sheet, and get a general schedule that never
    // mentioned it - seven of the eight types reached the table.
    final Project withFooting = _projectWithWalls();
    withFooting.setValue('combinedFootings', 'dead1', 900.0);
    withFooting.setValue('combinedFootings', 'dead2', 900.0);
    withFooting.setValue('combinedFootings', 'qAll', 200.0);
    withFooting.setValue('combinedFootings', 'eSoil', 20000.0);
    withFooting.setValue('combinedFootings', 'fcu', 30.0);
    withFooting.setValue('combinedFootings', 'fy', 400.0);
    final List<BarRow> withRows = barRowsForModel(_building(withFooting), withFooting);
    final List<BarRow> cf = withRows
        .where((BarRow r) => r.element == 'CF1')
        .toList(growable: false);
    expect(cf, isNotEmpty,
        reason: 'the project holds a combined footing and the schedule has no '
            'row for it');
    // A number, not a place in the table: a count a man can order steel on.
    expect(cf.every((BarRow r) => r.count > 0), isTrue,
        reason: 'every combined-footing row carries a count');
    // And it is on the plate, not only in the list.
    final List<String> page = <String>[
      for (final PlateView v in GeneralSchedulePlate(rows: withRows).viewsAt(1))
        ...v.view.entities.whereType<Txt>().map((Txt t) => t.text),
    ];
    for (final BarRow r in cf) {
      expect(page, contains(r.mark), reason: '${r.mark} not in the plate');
    }
    // A project that holds no combined footing gets no row and no refusal: the
    // element is absent, not broken.
    expect(
      rows.where((BarRow r) => r.element == 'CF1'),
      isEmpty,
      reason: 'no combined footing is entered in the base project',
    );
  });

  test('a combined footing without its soil report is a named refusal, not a zero', () {
    final Project partial = _projectWithWalls();
    partial.setValue('combinedFootings', 'dead1', 900.0);
    partial.setValue('combinedFootings', 'dead2', 900.0);
    final List<BarRow> rowsHere =
        barRowsForModel(_building(partial), partial);
    final BarRow refusal =
        rowsHere.firstWhere((BarRow r) => r.element == 'CF1');
    expect(refusal.isCounted, isFalse);
    expect(refusal.uncounted, contains('bearing pressure'));
  });

  test('a refused wall design is a printed, named row', () {
    final Project missingWallInputs = referenceProject();
    final BuildingModel withWall = _building(missingWallInputs);
    final List<BarRow> refusedRows = barRowsForModel(
      withWall,
      missingWallInputs,
    );
    final List<String> page = <String>[
      for (final PlateView v in GeneralSchedulePlate(
        rows: refusedRows,
      ).viewsAt(1))
        ...v.view.entities.whereType<Txt>().map((Txt t) => t.text),
    ];
    final BarRow refusal = refusedRows.firstWhere(
      (BarRow row) => row.element.startsWith('WALL-REFUSED-'),
    );
    expect(refusal.isCounted, isFalse);
    expect(page, contains(refusal.mark));
    final BridgeResult schedule = const PlateBridge().generalScheduleSheet(
        project: referenceProject().name,
      rows: refusedRows,
      sheetNo: 'S-12',
    );
    expect(
      schedule.plates
          .expand((BridgePlate p) => p.notes)
          .any(
            (String note) =>
                note.contains(refusal.mark) && note.contains('not counted'),
          ),
      isTrue,
    );
  });

  test('uncounted rows print dashes instead of zero quantities', () {
    final BarScheduleTable table = BarScheduleTable(
      rows: const <BarRow>[
        BarRow(
          mark: 'W1',
          diameterMm: 0,
          count: 0,
          cutLengthMm: 0,
          shape: '',
          bends: 0,
          element: 'W1',
          uncounted: 'design refused',
        ),
      ],
      title: '',
      showTotals: false,
    );
    final List<String> cells = table
        .entities(at: const Pt(0, 100))
        .whereType<Txt>()
        .map((Txt text) => text.text)
        .toList(growable: false);
    expect(cells, isNot(contains('Ø0')));
    expect(cells, isNot(contains('0.0')));
    expect(cells, isNot(contains('0')));
    expect(
      cells.where((String cell) => cell == '-').length,
      greaterThanOrEqualTo(6),
    );
  });  test('a row with no count is not counted in the total', () {
    // A dash in the count column that the mass total still adds is a bar of no
    // length priced as zero, and a total that quietly includes it is wrong by
    // nothing a reader can see. The total is the counted rows' own sum, rounded
    // the way the table rounds it.
    final BarScheduleTable table = BarScheduleTable(rows: rows, title: 'T');
    double massOf(BarRow r) =>
        r.count * r.cutLengthMm / 1000 * r.diameterMm * r.diameterMm / 162;
    final double sum = rows
        .where((BarRow r) => r.isCounted)
        .fold<double>(0, (double a, BarRow r) => a + massOf(r));
    expect(rows.any((BarRow r) => !r.isCounted), isTrue);
    expect(sum, greaterThan(0));
    expect(table.totalMassKg, closeTo((sum * 10).roundToDouble() / 10, 1e-9));
  });
}
