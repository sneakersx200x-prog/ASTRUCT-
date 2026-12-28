// The sheet's line about the buckling length has to match the alpha it is
// describing.
//
// A report that says "the pinned limit of p.6-45" over a computed 0.80 is worse
// than a wrong number in the code: the engineer reads the sentence and stops
// checking. So the line is built from the group's own alphas, and this is the
// test that says so.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/report/column_report.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

BuildingModel _model({required bool momentResisting}) {
  final Project project = Project(name: 'report line');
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
  test('a pinned base is described as the pinned limit', () {
    final ColumnsDesign d =
        modelColumnDesign(_model(momentResisting: false), _config);
    expect(d.groups, isNotEmpty);
    for (final ColumnGroupResult g in d.groups) {
      expect(g.alphaBottom, 10, reason: '${g.code}: the base alpha');
      final String line = effectiveLengthLine('en', g);
      expect(line, contains('p.6-45'),
          reason: '${g.code}: the line must cite the clause the 10 comes from');
      expect(line, contains('not designed for moment'),
          reason: '${g.code}: the line must say why the base is pinned');
      // ignore: avoid_print
      print('${g.code}: $line');
    }
  });

  test('the line changes when the switch does, and carries the real number',
      () {
    final ColumnsDesign pinned =
        modelColumnDesign(_model(momentResisting: false), _config);
    final ColumnsDesign fixed =
        modelColumnDesign(_model(momentResisting: true), _config);
    final ColumnGroupResult p = pinned.groups.first;
    final ColumnGroupResult f = fixed.groups.first;
    expect(p.code, f.code);

    final String pLine = effectiveLengthLine('en', p);
    final String fLine = effectiveLengthLine('en', f);
    expect(fLine, isNot(pLine), reason: 'the line has to follow the alpha');
    expect(f.alphaBottom!, lessThan(10));
    expect(fLine, isNot(contains('not designed for moment')));
    expect(fLine, contains(f.alphaBottom!.toStringAsFixed(2)),
        reason: 'the line has to print the number it is describing');
    expect(fLine, contains('Eq 6-35'));
    // ignore: avoid_print
    print('${p.code} pinned: $pLine');
    // ignore: avoid_print
    print('${f.code} resisting: $fLine');
  });

  test('the line is not the same sentence for every group', () {
    // A line assembled once and printed on every sheet would pass the two
    // tests above and still be wrong for a group whose alpha differs.
    final ColumnsDesign d =
        modelColumnDesign(_model(momentResisting: false), _config);
    final Set<String> lines = <String>{
      for (final ColumnGroupResult g in d.groups) effectiveLengthLine('en', g),
    };
    expect(lines.length, greaterThan(1),
        reason: 'groups with different alphas cannot share one sentence');
  });
}
