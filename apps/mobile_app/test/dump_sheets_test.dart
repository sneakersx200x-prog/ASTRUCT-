// Dumps every sheet of the set as a DXF file, so the set can be rendered and
// looked at. Not part of the gate: a build aid.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/column_engine.dart';
import 'package:astruct/column_convergence.dart';
import 'package:astruct/cover_inputs.dart';
import 'package:astruct/dxf/shop_sheets.dart';
import 'package:astruct/dxf/stair_sheet.dart';
import 'package:astruct/footing_engine.dart';
import 'package:astruct/stair_engine.dart';
import 'package:astruct/stairs_project.dart';
import 'package:astruct/app_state.dart' show SlabSettings;

import 'schedule_materials_fixture.dart';
import 'fixtures/his_project.dart';

void main() {
  setUp(projectWithMaterials);

  test('dump the set', () {
    final p = hisProject();
    final model = p.model;
    final name = 'مبنى سكني · ٦ أدوار · \u2066١٥ × ١٢\u2069';
    final covers = const CoverInputs(durabilityCoverMm: 35);
    final stair = StairsProject(
      base: const StairInput(fy: 400, fcu: 30, coverMm: 20),
    )..covers = covers;
    final footings = footingsForModel(model, config: sampleFootingsConfig);
    final sheets = builtShopSheets(
      model: model,
      columns: convergeColumns(
        model,
        config: const ColumnsConfig(fcu: 30, fy: 400),
      ).design,
      footings: footings,
      projectName: name,
      levelNote: '-1.500 m',
      coverNote: '50 mm',
      concreteNote: 'fcu 30 N/mm2',
      covers: covers,
      // The slab inputs the project carries. The app reads them from the open
      // project; this harness has no project file, so it hands the sheet the
      // grades and the slab his own workbook designs at.
      slabSettings: const SlabSettings(
        fcu: 30,
        fy: 400,
        cover: 20,
        barDiameter: 12,
        thicknessMm: 140,
        durabilityCoverMm: 35,
      ),
      stairSheet: stairSheetDxf(
        detail: stair.detail,
        projectName: name,
        levelNote: '3.000 m',
        cover: stair.cover,
        date: DateTime(2026, 12, 27),
      ),
      date: DateTime(2026, 12, 27),
    );
    final dir = Directory('/tmp/out')..createSync(recursive: true);
    final index = StringBuffer();
    for (final s in sheets) {
      final f = File('${dir.path}/${s.number}.dxf');
      f.writeAsStringSync(s.sheet.toDxf());
      final e = s.sheet.extent;
      index.writeln('${s.number}\t${s.title}\t${e.minX}\t${e.minY}\t${e.maxX}\t${e.maxY}\t${s.sheet.entities.length}');
    }
    File('${dir.path}/index.tsv').writeAsStringSync(index.toString());
  });
}
