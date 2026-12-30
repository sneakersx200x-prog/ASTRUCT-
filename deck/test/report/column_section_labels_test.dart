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
import 'package:astruct/engine/input/project/storage_keys.dart';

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
    p.put(StorageKey.modelColumnEndCase, 2.0);
    for (final MapEntry<String, double> v in <String, double>{
      'gConc': 25, 'finishes': 1.5, 'plaster': 0.5, 'partitions': 1.0,
      'extra': 0.5, 'roofFinishes': 1.5, 'live': 2.0, 'roofLive': 1.5,
    }.entries) {
      p.put(StorageKey.of('loads', v.key)!,  v.value);
    }
    p.put(StorageKey.slabFcu, 30.0);
    p.put(StorageKey.slabFy, 420.0);
    final BuildingModel model = state.model!;
    final ProjectReading reading = ProjectReading.read(project: p, model: model);
    final ColumnsDesign design = reading.columns!;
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
