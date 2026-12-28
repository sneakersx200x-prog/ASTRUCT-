// The register's paper is a measurement of the building, and this holds it.
//
// `measuredPaper` and `measuredScale` are a record, and a record that nothing
// re-measures drifts: the numbers in the register were read off a stack that
// drew one element per plate, and a paper that is wrong never complains - the
// sheet prints and reads as finished. So the plates the building can drive are
// measured here on the reference building (15 x 12 m, five storeys, 900 m2) and
// the register is held to the result.
//
// The rule being held is the print rule, not a preference: the smallest
// standard sheet on which the whole plate is one sheet and its smallest printed
// word is at least 2.5 mm. A plate that needs two sheets has not been measured
// at that size - it has been split, and the register would be recording a paper
// the drawing does not fit on.
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

const List<PaperSize> _sizes = <PaperSize>[
  PaperSize.a4,
  PaperSize.a3,
  PaperSize.a2,
  PaperSize.a1,
  PaperSize.a0,
];

int _barCount(double areaMm2, double barMm) {
  final double one = 3.141592653589793 * barMm * barMm / 4;
  if (one <= 0) return 1;
  final int n = (areaMm2 / one).round();
  return n < 1 ? 1 : n;
}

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
          topCount: _barCount(design.design.asNegMm2, design.inputs.topBarMm),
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
  final ColumnsDesign design = modelColumnDesign(model, config);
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
        const PlateBridge().beamSheet(rows: rows, sheetNo: 'S-08');
    expect(built.ok, isTrue, reason: built.message);
    // One sheet per section: the building designs four sections, so four
    // sheets. A building that designs a fifth needs a fifth number in the
    // register, and this fails by name rather than drawing it as S-08 again.
    expect(built.plates.length, 4);
    final List<String> numbers = <String>[
      for (final BridgePlate p in built.plates) p.block.sheetNo,
    ];
    expect(numbers, <String>['S-08', 'S-08b', 'S-08c', 'S-08d']);

    for (final BridgePlate plate in built.plates) {
      final ({PaperSize paper, String scale, double fill})? fit =
          _smallestSheet(plate.viewsAt, plate.block.sheetNo);
      expect(fit, isNotNull,
          reason: 'no standard sheet holds ${plate.block.sheetNo} as one sheet');
      final PlateEntry entry = PlateRegister.byNumber(plate.block.sheetNo)!;
      expect(entry.measuredPaper, fit!.paper.code,
          reason: '${plate.block.sheetNo} is registered at '
              '${entry.measuredPaper} and measures ${fit.paper.code}');
      expect(entry.measuredScale, fit.scale);
    }
  });

  test('S-06: the register holds the building\'s paper, not a sample\'s', () {
    final List<ColumnRow> rows = _columnRows(model, project, <String>[]);
    final BridgeResult built =
        const PlateBridge().columnSheet(rows: rows, sheetNo: 'S-06');
    expect(built.ok, isTrue, reason: built.message);
    final ({PaperSize paper, String scale, double fill})? fit =
        _smallestSheet(built.plates.first.viewsAt, 'S-06');
    expect(fit, isNotNull, reason: 'no standard sheet holds S-06 as one sheet');
    final PlateEntry entry = PlateRegister.byNumber('S-06')!;
    expect(entry.measuredPaper, fit!.paper.code);
    expect(entry.measuredScale, fit.scale);
  });
}
