// Every column of the reference building, before and after the per-axis fix,
// with the numbers the engine itself produced. Nothing is typed in by hand.
//
// `dart run tool/column_report.dart` prints the tables; `... csv` prints the
// same rows as CSV. Two loads are printed per row and they are not the same
// number: the load the design used for that group of storeys, and the reaction
// of one floor of that column line. Printing one and reading it as the other is
// how a 500x500 column looks like it shrank to 300x300 on the same load.
import 'dart:io';
import 'dart:math' as math;

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import '../test/fixtures/cover_fixture.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

String f(double v, int d) => v.toStringAsFixed(d);

/// Diagnostics go to stderr so `... csv` on stdout is a file you can open.
void _log(String s) => stderr.writeln(s);

final List<List<String>> _rows = <List<String>>[];

void row(List<String> r) => _rows.add(r);

void main(List<String> args) {
  final bool csv = args.contains('csv');

  final Project after = referenceProject();
  after.put(StorageKey.modelColumnBraceX, 1);
  after.put(StorageKey.modelColumnBraceY, 2);
  after.put(StorageKey.modelBraceConditions, true);

  // The same building as the engine read it before the fix: one ratio for both
  // axes, and that ratio was the governing one (1.20, unbraced).
  final Project before = referenceProject();
  before.put(StorageKey.modelColumnBraceX, 2);
  before.put(StorageKey.modelColumnBraceY, 2);

  List<ColumnGroupResult> run(Project p, String label) {
    final BuildingModel model = referenceBuilding(p);
    final ColumnsConfig config = columnsConfigOf(
      model: model,
      project: p,
      fcu: p.get<num>(StorageKey.slabFcu)?.toDouble(),
      fy: p.get<num>(StorageKey.slabFy)?.toDouble(),
    );
    final LateralCases lc = lateralCasesOf(p, model: model);
    final double hoM = config.hTypicalM - config.beamMaxDepthMm / 1000;
    _log('[$label] lateral cases reaching this design: ${lc.cases.length}');
    _log('[$label] alpha top (case ${config.topEndCase?.number}) = '
        '${alphaForEndCase(config.topEndCase)}, bottom '
        '(case ${config.bottomEndCase?.number}) = '
        '${alphaForEndCase(config.bottomEndCase)}');
    _log('[$label] H_o = ${f(hoM, 2)} m (storey ${f(config.hTypicalM, 2)} - '
        'beam ${config.beamMaxDepthMm} mm)');
    _log('[$label] ke X = ${config.effectiveLengthX.ratio} '
        '(${config.effectiveLengthX.source}) · ke Y = '
        '${config.effectiveLengthY.ratio} (${config.effectiveLengthY.source}) '
        '· H_e X ${f((config.effectiveLengthX.ratio ?? 0) * hoM, 2)} m · '
        'H_e Y ${f((config.effectiveLengthY.ratio ?? 0) * hoM, 2)} m');
    final ColumnsDesign d = modelColumnDesign(model, lc.cases, config);
    if (d.refusal != null) {
      _log('[$label] REFUSED: ${d.refusal}');
      return const <ColumnGroupResult>[];
    }
    return <ColumnGroupResult>[
      for (final ColumnGroupResult g in d.groups)
        if (g.active && g.bMm > 0 && g.hMm > 0) g,
    ];
  }

  final List<ColumnGroupResult> a = run(after, 'after');
  final List<ColumnGroupResult> b = run(before, 'before');
  final Map<String, ColumnGroupResult> bm = <String, ColumnGroupResult>{
    for (final ColumnGroupResult g in b) g.code: g,
  };

  for (final ColumnGroupResult g in a) {
    final ColumnGroupResult? o = bm[g.code];
    row(<String>[
      'building',
      g.code,
      f(g.storeyLoadKN, 1),
      f(g.reactionKN, 1),
      o == null ? '-' : '${f(o.bMm, 0)}x${f(o.hMm, 0)}',
      '${f(g.bMm, 0)}x${f(g.hMm, 0)}',
      o == null ? '-' : f(o.steelKg, 1),
      f(g.steelKg, 1),
      f(g.axialUtil, 3),
      f(g.bendingUtil, 3),
      f(g.lambda, 2),
    ]);
  }
  double sb = 0;
  double sa = 0;
  for (final ColumnGroupResult g in a) {
    sb += bm[g.code]?.steelKg ?? 0;
    sa += g.steelKg;
  }
  _log('building totals: steel before ${f(sb, 1)} kg, after ${f(sa, 1)} kg, '
      'delta ${f(sa - sb, 1)} kg');

  // The case the fix bites: one interior column, N 900 kN applied per floor,
  // Mx 300 / My 150 kNm, storey 6.00 m, deepest beam 300 mm, case 1 both ends.
  ColumnsConfig tallConfig(BraceState x, BraceState y) => ColumnsConfig(coverMm: testCoverMm, 
        fcu: 30,
        fy: 420,
        hGroundM: 6.0,
        hTypicalM: 6.0,
        beamMaxDepthMm: 300,
        braceX: x,
        braceY: y,
        braceWallsConcrete: true,
        braceSymmetric: true,
        braceNoLargeOpenings: true,
        braceNoSuddenStiffness: true,
        braceUniformLoads: true,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
      );
  // One column, so the building this case describes has one axis in each
  // direction and one crossing: index 0 on both is that crossing, not a
  // default. The case has no model behind it - it is a column put on paper to
  // compare one ratio with another - and a position is still stated because a
  // column with no place in a grid is a column the drawing cannot name.
  const int onlyAxis = 0;
  ColumnsDesign tallDesign(ColumnsConfig cfg) => ColumnsDesign(cfg, <ColumnLocation>[
        ColumnLocation(
          id: 1,
          xIndex: onlyAxis,
          yIndex: onlyAxis,
          type: ColumnType.interior,
          reactionKN: 900,
          deadKN: null,
          baseDeadKN: null,
          mxKNm: 300,
          myKNm: 150,
        ),
      ]);
  for (final (String label, BraceState x, BraceState y)
      in <(String, BraceState, BraceState)>[
    ('tall: before (one governing ratio)',
        BraceState.unbraced, BraceState.unbraced),
    ('tall: after (X braced, Y not)', BraceState.braced, BraceState.unbraced),
    ('tall: both braced', BraceState.braced, BraceState.braced),
  ]) {
    final ColumnsConfig cfg = tallConfig(x, y);
    final ColumnGroupResult g = tallDesign(cfg).groups.last;
    row(<String>[
      label,
      g.code,
      f(g.storeyLoadKN, 1),
      f(g.reactionKN, 1),
      '-',
      '${f(g.bMm, 0)}x${f(g.hMm, 0)}',
      '-',
      f(g.steelKg, 1),
      f(g.axialUtil, 3),
      f(g.bendingUtil, 3),
      f(g.lambda, 2),
    ]);
    _log('$label: ke X ${cfg.effectiveLengthX.ratio} ke Y '
        '${cfg.effectiveLengthY.ratio} -> ${f(g.bMm, 0)}x${f(g.hMm, 0)} '
        '${f(g.steelKg, 1)} kg axial ${f(g.axialUtil, 3)} lambda ${f(g.lambda, 2)}');
  }

  if (csv) {
    print('scenario,column,group_load_kN,floor_reaction_kN,b_x_h_before,'
        'b_x_h_after,steel_kg_before,steel_kg_after,axial,bending,lambda');
    for (final List<String> r in _rows) {
      print(r.join(','));
    }
  } else {
    print('');
    print('| scenario | column | group load kN | floor reaction kN | b x h '
        'before | b x h after | steel kg before | steel kg after | axial | '
        'bending | lambda |');
    print('|---|---|---|---|---|---|---|---|---|---|---|');
    for (final List<String> r in _rows) {
      print('| ${r.join(' | ')} |');
    }
  }
}
