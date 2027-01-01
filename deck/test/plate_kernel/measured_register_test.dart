// The register's paper is a measurement of the building, and this holds it.
//
// `measuredPaper` and `measuredScale` are a record, and a record that nothing
// re-measures drifts: the numbers in the register were read off a stack that
// drew one element per plate, and a paper that is wrong never complains - the
// sheet prints and reads as finished. So the plates the building can drive are
// measured here on the reference building (15 x 12 m, five storeys, 900 m2) and
// the register is held to the result.
//
// The rule being held is the print rule, not a preference: the register's paper
// and scale must be a size and a scale the plate actually composes at - one
// sheet, nothing refused, no word under 2.5 mm. The smallest such sheet is the
// tool's answer, printed for whoever chooses; the register may take a larger
// one, because a plate at a scale nobody reads on site is a plate that is not
// used, and 40 per cent of a large sheet costs less than a drawing that cannot
// be measured off.
//
// Two rules for the measuring itself, learned the hard way and written here so
// the next reader meets them before measuring: read every sheet the composer
// returns AND every refusal beside it, because a partial set comes back as a
// sheet carrying only the views that fitted; and offer the plate every standard
// scale, rebuilding its views at each, because a plate measured only at the
// scale its views were built at is measured at one scale and reported as if it
// had no others.
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart'
    as engine_bars show barCountFor;
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:flutter_test/flutter_test.dart';

const List<PaperSize> _sizes = <PaperSize>[
  PaperSize.a4,
  PaperSize.a3,
  PaperSize.a2,
  PaperSize.a1,
  PaperSize.a0,
];

// The count the DRAWING carries, not a count of this file's own making.
//
// This used to be `(area / (pi d^2 / 4)).round()` with a floor of one, while the
// engine's own rule is `max(2, ceil())`. The two disagree wherever the area is
// not a whole number of bars: a requirement of 3.4 bars is 4 on the drawing and
// was 3 here, and half a bar is 2 on the drawing and was 1 here. A register that
// measures less steel than the sheet carries is worse than no register.
int _barCount(double areaMm2, double barMm) => engine_bars.barCountFor(areaMm2, barMm);

/// Every span of every beam line, from the building's own design.
List<BeamRow> _beamRows(BuildingModel model, List<String> refusals) =>
    beamRowsFromModel(
      model,
      refusals: refusals,
      reason: (BeamLine line) =>
          beamLineRefusalKey(model, line) ?? 'the design gave no section',
      section: (BeamLine line) {
        final BeamLineDesign? design = designBeamLineWithLoads(model, line);
        if (design == null) return null;
        return BeamSection(
          widthMm: design.design.widthMm,
          depthMm: design.design.depthMm,
          coverMm: design.inputs.coverMm,
          bottomBarMm: design.inputs.bottomBarMm,
          bottomCount:
              _barCount(design.design.asPosMm2, design.inputs.bottomBarMm),
          topBarMm: design.inputs.topBarMm,
          // The top face is detailed for max(asNeg, asMin): a face whose
          // moment needs less than the minimum steel is still drawn at the
          // minimum, so a count from asNegMm2 alone prints fewer bars than the
          // sheet. Same rule as the engine at beam_design.dart:747.
          topCount: _barCount(
            design.design.asNegMm2 > design.design.asMinMm2
                ? design.design.asNegMm2
                : design.design.asMinMm2,
            design.inputs.topBarMm,
          ),
          stirrupMm: design.design.stirrupBarMm,
          stirrupSpacingMm: design.design.stirrupSpacingMm,
          stirrupLegs: design.design.stirrupLegs.toInt(),
        );
      },
    );

/// Every column group the building's own column design reaches.
List<ColumnRow> _columnRows(
    BuildingModel model, Project project, List<String> refusals) {
  final ColumnsConfig config = columnsConfigOf(
    model: model,
    project: project,
    fcu: project.value<num>('slab', 'fcu')?.toDouble(),
    fy: project.value<num>('slab', 'fy')?.toDouble(),
  );
  final ColumnsDesign design =
      modelColumnDesign(model, lateralCasesOf(project).cases, config);
  if (design.refusal != null) refusals.add(design.refusal!);
  return <ColumnRow>[
    for (final ColumnGroupResult g in design.groups)
      if (g.active && g.bMm > 0 && g.hMm > 0)
        ColumnRow(
          mark: g.code,
          widthMm: g.bMm,
          depthMm: g.hMm,
          coverMm: config.coverMm,
          bars: <ColumnBarSet>[
            ColumnBarSet(
              mark: '1',
              diameterMm: g.barDiaMm,
              count: _barCount(g.steelPct / 100 * g.bMm * g.hMm, g.barDiaMm),
              role: 'main',
            ),
          ],
          tieDiameterMm: g.stirrupDiaMm,
          tieSpacingMm: g.stirrupMidMm,
          tieLegs: 3,
        ),
  ];
}

/// The smallest standard sheet that holds [views] as one sheet with no word
/// under 2.5 mm, and the scale it drew them at.
({PaperSize paper, String scale, double fill})? _smallestSheet(
    List<PlateView> Function(double) build, String sheetNo) {
  for (final PaperSize size in _sizes) {
    final LayoutResult r = const LayoutEngine().compose(
      views: build(20),
      viewsAt: build,
      paper: Paper(size: size),
      block: TitleBlock(project: 'REFERENCE', title: 'MEASURED', sheetNo: sheetNo),
    );
    // One sheet, and nothing left over: a partial set carries a sheet that is
    // missing a view, and its paper is the paper of a plate nobody drew.
    if (r.sheets.length != 1 || r.refusals.isNotEmpty) continue;
    final SheetLayout s = r.sheets.first;
    if (s.smallestPrintedTextMm < 2.5) continue;
    return (paper: size, scale: s.scaleLabel, fill: s.fillRatio);
  }
  return null;
}

/// The register's own paper and scale, held to a composition of the plate at
/// that scale.
///
/// The views are built at the registered denominator, so the composer cannot
/// quietly draw the plate at a different scale and still pass: the sheet it
/// returns must carry the registered scale, be one sheet, and have nothing
/// refused beside it.
void _holdsRegister(List<PlateView> Function(double) build, PlateEntry entry) {
  final PaperSize? size = PaperSize.values
      .where((PaperSize s) => s.code == entry.measuredPaper)
      .firstOrNull;
  expect(size, isNotNull,
      reason: '${entry.number} is registered on ${entry.measuredPaper}, which '
          'is not a standard size');
  final double d = double.parse(entry.measuredScale!.split(',').last.split(':').last.trim());
  // Composed the way the set is composed - the plate offered every scale it
  // allows, not just the one the register records - so the count and the scale
  // the register holds are the composer's answer, not a second opinion.
  final LayoutResult r = const LayoutEngine().composeSet(
    plates: <PlateRequest>[
      PlateRequest(
        views: build(d),
        viewsAt: build,
        block: TitleBlock(
            project: 'REFERENCE', title: 'MEASURED', sheetNo: entry.number),
      ),
    ],
    paper: Paper(size: size!),
    smallest: size,
  );
  expect(r.refusals, isEmpty,
      reason: '${entry.number} does not compose on ${entry.measuredPaper} at '
          '${entry.measuredScale}: ${r.refusals.join('; ')}');
  // The register records the count the composer produced, and this is where
  // the two are held together: a hand-edited number, or a plate that quietly
  // changed how many sheets it takes, parts here. The count is a result, not a
  // target - one sheet is not better than three if the one sheet prints its
  // words too small to read.
  if (entry.measuredSheets > 0) {
    expect(r.sheets.length, entry.measuredSheets,
        reason: '${entry.number} takes ${r.sheets.length} sheets on '
            '${entry.measuredPaper} at ${entry.measuredScale}, and the '
            'register records ${entry.measuredSheets}');
  }
  expect(r.sheets.first.scaleLabel, entry.measuredScale,
      reason: '${entry.number} composes on ${entry.measuredPaper} at '
          '${r.sheets.first.scaleLabel}, and the register records '
          '${entry.measuredScale}');
  expect(r.sheets.first.smallestPrintedTextMm, greaterThanOrEqualTo(2.5));
}

/// A not-to-scale plate prints no scale, in either language, and the composer
/// refuses a sheet that mixes a schedule with a drawing that has one.
void _holdsNotToScale(
    List<PlateView> Function(double) build, PlateEntry entry) {
  expect(entry.measuredScale, 'NTS');
  final PaperSize size = PaperSize.values
      .firstWhere((PaperSize s) => s.code == entry.measuredPaper);
  final LayoutResult r = const LayoutEngine().compose(
    views: build(20),
    viewsAt: build,
    paper: Paper(size: size),
    block: TitleBlock(project: 'R', title: 'T', sheetNo: entry.number),
  );
  expect(r.refusals, isEmpty, reason: r.refusals.join('; '));
  expect(r.sheets.length, 1);
  expect(r.sheets.first.scaleLabel, 'NOT TO SCALE');
  expect(r.sheets.first.block.fields['SCALE'], 'NOT TO SCALE');
  expect(r.sheets.first.smallestPrintedTextMm, greaterThanOrEqualTo(2.5));

  // The Arabic block says the same thing in Arabic, and prints no number.
  final LayoutResult ar = const LayoutEngine().compose(
    views: build(20),
    viewsAt: build,
    paper: Paper(size: size),
    block: TitleBlock(
      project: 'R',
      title: 'T',
      sheetNo: entry.number,
      language: PlateLanguage.arabic,
    ),
  );
  // The Arabic block carries the Arabic words, and no number anywhere in it.
  expect(ar.sheets.first.block.fields.values, contains('بدون مقياس'));
  for (final String v in ar.sheets.first.block.fields.values) {
    expect(v, isNot(contains('1:')));
  }

  // A table beside a drawing is no longer refused here: that rule is gone, and
  // the case is held by its own test in every_plate_prints_its_words_test,
  // which composes a real table with a real section and checks that the table
  // says NOT TO SCALE under itself while the section prints its scale.
}

void main() {
  final Project project = referenceProject();
  final BuildingModel model = referenceBuilding(project);

  test('the reference building designs its beams and its columns', () {
    final List<String> refusals = <String>[];
    final List<BeamRow> beams = _beamRows(model, refusals);
    expect(refusals, isEmpty, reason: refusals.join('\n'));
    // 4 lines across the 6 m bays with 2 spans each, 3 lines along the 5 m
    // bays with 3 spans each: 8 + 9 spans, one row each.
    expect(beams.length, 17);
    expect(beams.map((BeamRow b) => b.spanMm).toSet(), <double>{5000, 6000});

    final List<String> columnRefusals = <String>[];
    final List<ColumnRow> columns = _columnRows(model, project, columnRefusals);
    expect(columnRefusals, isEmpty, reason: columnRefusals.join('\n'));
    // Twelve columns, each designed in a group per storey that differs.
    expect(columns.length, greaterThanOrEqualTo(12));
  });

  test('every beam detail sheet holds the paper measured on the building',
      () {
    final List<BeamRow> rows = _beamRows(model, <String>[]);
    final BridgeResult built =
        const PlateBridge().beamSheet(
        project: referenceProject().name,rows: rows, sheetNo: 'S-08');
    expect(built.ok, isTrue, reason: built.message);
    // Two plates, and the reason is a scale: S-08 carries the schedule and the
    // elevations, S-08B the sections. They were one plate until the sections
    // declared that they may not print coarser than 1:20 while an elevation of
    // a building this size needs 1:50 to fit a sheet at all - and a plate is
    // built at one scale, so one plate composed at no scale and the whole set
    // was refused. Three plates was the older shape and it sent the reader
    // looking for the schedule to read the elevation in his hand.
    expect(built.plates.length, 2);
    final List<String> numbers = <String>[
      for (final BridgePlate p in built.plates) p.block.sheetNo,
    ];
    expect(numbers, <String>['S-08', 'S-08B']);

    // Held to what the app actually produces, not to a recomposition with a
    // different title block: the register records the sheets the exporter
    // writes, so the exporter is what it is measured against.
    final PlateEntry entry = PlateRegister.byNumber('S-08')!;
    final PaperSize? paper = PaperSize.values
        .where((PaperSize s) => s.code == entry.measuredPaper)
        .firstOrNull;
    expect(paper, isNotNull);
    final ExportResult out =
        const PlateExporter().write(built.plates, size: paper!);
    expect(out.ok, isTrue, reason: out.refusals.join('; '));
    expect(out.sheets.length, entry.measuredSheets,
        reason: 'S-08 takes ${out.sheets.length} sheets on '
            '${entry.measuredPaper}, and the register records '
            '${entry.measuredSheets}');
    // The register holds every scale the plate prints, not the first sheet's:
    // a record of one number beside a five-sheet plate is a record that lies
    // about four of them.
    final Set<String> printed = <String>{
      for (final SheetLayout sh in out.sheets)
        for (final String s in sh.scaleLabel.split(',')) s.trim(),
    };
    final Set<String> recorded = <String>{
      for (final String s in entry.measuredScale.split(',')) s.trim(),
    };
    expect(printed, recorded,
        reason: 'S-08 prints ${printed.join(', ')} on ${entry.measuredPaper}, '
            'and the register records ${entry.measuredScale}');
    expect(out.sheets.first.smallestPrintedTextMm, greaterThanOrEqualTo(2.5));
    // The plate is printable: the largest paper gives sheets, and every sheet
    // it gives prints its words at a size a person can read. A plate that fits
    // no single sheet is still a plate, as long as the sheets it takes exist.
    final ExportResult big =
        const PlateExporter().write(built.plates, size: PaperSize.a0);
    expect(big.sheets, isNotEmpty,
        reason: 'S-08 gives no sheet even on A0: ${big.refusals.join('; ')}');
    for (final SheetLayout sh in big.sheets) {
      expect(sh.smallestPrintedTextMm, greaterThanOrEqualTo(2.5));
    }
  });

  test('S-06: the register holds the building\'s paper, not a sample\'s', () {
    final List<ColumnRow> rows = _columnRows(model, project, <String>[]);
    final BridgeResult built =
        const PlateBridge().columnSheet(
        project: referenceProject().name,rows: rows, sheetNo: 'S-06');
    expect(built.ok, isTrue, reason: built.message);
    _holdsRegister(built.plates.first.viewsAt, PlateRegister.byNumber('S-06')!);
  });

  test('S-05: the column plan is registered at a sheet it composes on', () {
    final List<String> refusals = <String>[];
    final GeneralPlanInput? plan = generalPlanFromModel(
      plannedReferenceBuilding(project),
      title: 'COLUMN PLAN',
      refusals: refusals,
    );
    final List<ColumnRow> rows =
        columnRowsForModel(model, project, refusals: refusals);
    expect(refusals, isEmpty, reason: refusals.join('\n'));
    expect(rows.length, greaterThanOrEqualTo(12));
    expect(plan, isNotNull);

    final BridgeResult built = const PlateBridge()
        .columnPlanSheet(
        project: referenceProject().name,plan: plan!, rows: rows, sheetNo: 'S-05');
    expect(built.ok, isTrue, reason: built.message);
    _holdsRegister(built.plates.first.viewsAt, PlateRegister.byNumber('S-05')!);
  });

  test('S-12: the general bar schedule is not to scale, and says so', () {
    final List<String> refusals = <String>[];
    final List<BarRow> rows = barRowsForModel(model, project, refusals: refusals);
    // The schedule now reads the walls, the footings and the stair as well as
    // the three it read before. This project enters no storey height, so the
    // stair has no design to count and the schedule says so by name: a general
    // schedule that leaves the stair out in silence is a schedule that says the
    // building has no stair.
    // The stair must be named, and nothing may be dropped in silence. It used
    // to demand that EVERY refusal was the stair's, which failed the moment
    // the schedule also named the walls it has none of and the waste
    // allowances it carries: those are named rows, not silence.
    expect(
      refusals.any((String r) => r.startsWith('ST1-1:')),
      isTrue,
      reason: refusals.join('\n'),
    );
    expect(
      refusals.every((String r) => r.contains(':')),
      isTrue,
      reason: 'a refusal with no name is silence: ${refusals.join('\n')}',
    );
    expect(rows.length, greaterThan(150));

    final BridgeResult built = const PlateBridge()
        .generalScheduleSheet(
        project: referenceProject().name,rows: rows, sheetNo: 'S-12');
    expect(built.ok, isTrue, reason: built.message);
    _holdsNotToScale(built.plates.first.viewsAt, PlateRegister.byNumber('S-12')!);
  });

  test('S-09: the slab plan is registered at a sheet it composes on', () {
    final List<String> refusals = <String>[];
    final GeneralPlanInput? plan = generalPlanFromModel(
      plannedReferenceBuilding(project),
      title: 'SLAB PLAN',
      refusals: refusals,
    );
    final List<SlabRow> rows = slabRowsFromModel(model, refusals: refusals);
    expect(refusals, isEmpty, reason: refusals.join('\n'));
    expect(rows.length, 6);
    expect(plan, isNotNull);

    final BridgeResult built = const PlateBridge()
        .slabPlanSheet(
        project: referenceProject().name,plan: plan!, rows: rows, sheetNo: 'S-09');
    expect(built.ok, isTrue, reason: built.message);
    _holdsRegister(built.plates.first.viewsAt, PlateRegister.byNumber('S-09')!);
  });
}
