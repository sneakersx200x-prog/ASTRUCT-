// The two dimensions on a column sheet are the group's own b and h.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/painters/column_section_geometry.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the drawn dimension is the group dimension', () async {
    final Directory dir = Directory('/tmp/labels-projects')
      ..createSync(recursive: true);
    final AppState state =
        AppState(store: ProjectStore(files: IoProjectFiles(dir)));
    await state.createProject(
      'labels',
      xSpans: <double>[5, 5, 5],
      ySpans: <double>[6, 6],
      floors: 5,
      storeyHeightM: 3.1,
      columnSideM: 0.5,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
    );
    final Project p = state.project!;
    p.setValue('model', 'columnEndCase', 2.0);
    // The bracing, stated per direction the way the columns screen states it
    // (1 braced, 2 unbraced). Without it the engine refuses every column -
    // cl 6-4-2's table has no row to read - and this test found no group to
    // measure: it reported "checked = 0" and a green check over nothing.
    p.setValue('model', 'columnBraceX', 2);
    p.setValue('model', 'columnBraceY', 2);
    for (final MapEntry<String, double> v in <String, double>{
      'gConc': 25, 'finishes': 1.5, 'plaster': 0.5, 'partitions': 1.0,
      'extra': 0.5, 'roofFinishes': 1.5, 'live': 2.0, 'roofLive': 1.5,
    }.entries) {
      p.setValue('loads', v.key, v.value);
    }
    p.setValue('slab', 'fcu', 30.0);
    p.setValue('slab', 'fy', 420.0);
    final BuildingModel model = state.model!;
    final ProjectReading reading = ProjectReading.read(project: p, model: model);
    final ColumnsDesign design = reading.columns!;
    // The building this fixture builds: 3 x 2 bays of 5 and 6 m, five storeys
    // of 3.1 m, a 500 mm square column. The design has to have produced groups,
    // or the loop below measures nothing.
    final int active =
        design.groups.where((ColumnGroupResult g) => g.active).length;
    expect(active, greaterThan(0),
        reason: 'the building has columns and the design refused all of them: '
            'nothing below this line measures anything');
    int checked = 0;
    for (final ColumnGroupResult g in design.groups) {
      if (!g.active) continue;
      final ColumnSectionGeometry geo = ColumnSectionGeometry.build(
        paperW: 120,
        paperH: 120,
        bMm: g.bMm,
        hMm: g.hMm,
        barCount: g.barCount,
        coverMm: design.config?.coverMm ?? 25,
        barDiaMm: g.barDiaMm,
        tieDiaMm: g.stirrupDiaMm,
      );
      final List<String> dims = <String>[
        for (final SheetLabel l in geo.labels)
          if (RegExp(r'^\d+$').hasMatch(l.text)) l.text,
      ];
      print('LABEL ${g.code} b=${g.bMm} h=${g.hMm} drawn=$dims');
      expect(dims.contains('${g.bMm.round()}'), isTrue,
          reason: '${g.code}: the width on the drawing is not b');
      expect(dims.contains('${g.hMm.round()}'), isTrue,
          reason: '${g.code}: the depth on the drawing is not h');
      checked++;
    }
    print('LABEL checked=$checked');
    expect(checked, greaterThan(0));
  });
}
