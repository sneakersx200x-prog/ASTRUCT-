// What the base end's alpha costs the whole building in steel.
//
// The switch on the footings screen moves H_e/H_o from 1.24 to 2.24 on C1-G1 -
// a buckling length 81% longer. This measures every column's steel in both
// positions, because the size of that number decides whether the default is a
// footnote or the largest engineering decision in the app.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

import 'measurement_log.dart';

BuildingModel _model({required bool momentResisting}) {
  final Project project = Project(name: 'base alpha steel');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  return BuildingModel(
        loads: LoadModel.reference(),
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    foundationsDesignedForMoment: momentResisting,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

const ColumnsConfig _config = ColumnsConfig(
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.two,
  bottomEndCase: ColumnEndCase.two,
);

void main() {
  test('every column, with the base pinned and with the base resisting', () {
    final ColumnsDesign pinned =
        modelColumnDesign(_model(momentResisting: false), _config);
    final ColumnsDesign resisting =
        modelColumnDesign(_model(momentResisting: true), _config);
    final Map<String, ColumnGroupResult> byCode = <String, ColumnGroupResult>{
      for (final ColumnGroupResult g in resisting.groups) g.code: g,
    };
    var steelPinned = 0.0;
    var steelResisting = 0.0;
    var bigger = 0;
    final List<String> rows = <String>[];
    for (final ColumnGroupResult g in pinned.groups) {
      final ColumnGroupResult? r = byCode[g.code];
      steelPinned += g.steelKg;
      if (r == null) continue;
      steelResisting += r.steelKg;
      if (g.bMm > r.bMm || g.hMm > r.hMm) bigger++;
      rows.add('- ${g.code}: pinned ${g.bMm.toInt()}x${g.hMm.toInt()} '
          '${g.steelKg.toStringAsFixed(0)} kg (H_e/H_o '
          '${g.designedLengthRatio!.toStringAsFixed(2)}) · resisting '
          '${r.bMm.toInt()}x${r.hMm.toInt()} ${r.steelKg.toStringAsFixed(0)} kg '
          '(H_e/H_o ${r.designedLengthRatio!.toStringAsFixed(2)})');
    }
    final double pct =
        (steelPinned - steelResisting) / steelResisting * 100;
    // ignore: avoid_print
    print('steel: base resisting ${steelResisting.toStringAsFixed(0)} kg -> '
        'base pinned ${steelPinned.toStringAsFixed(0)} kg '
        '(+${pct.toStringAsFixed(1)}%), ${bigger} of ${pinned.groups.length} '
        'groups bigger');
    recordMeasurement(
      'base-alpha-steel',
      'What alpha = 10 at the base costs the whole building',
      <String>[
        'Five storeys, 3x5 m by 2x6 m, 250x500 column, fcu 30, ends case 2.',
        'Steel with the foundations designed for moment: '
            '${steelResisting.toStringAsFixed(0)} kg.',
        'Steel with every base end at alpha = 10: '
            '${steelPinned.toStringAsFixed(0)} kg '
            '(+${pct.toStringAsFixed(1)}%).',
        'Sections bigger in $bigger of ${pinned.groups.length} groups.',
        '',
        ...rows,
      ],
    );
    expect(pinned.groups, isNotEmpty);
    expect(steelPinned, greaterThan(0));
  });
}
