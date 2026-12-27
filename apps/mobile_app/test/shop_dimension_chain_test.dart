// Two guards that were missing from the set.
//
// The first: every plan that carries a dimension chain prints the building's
// own size when the chain is added up. The bays are read off the drawing by the
// man setting the building out, and a chain that adds up to 9 m under a plan
// labelled 15 m is a building built to the wrong size.
//
// The second: one paper for the whole set. The size belongs to the project, and
// a set that mixes A2 and A3 is a set the site has to shrink to read.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/column_engine.dart';
import 'package:astruct/column_convergence.dart';
import 'package:astruct/cover_inputs.dart';
import 'package:astruct/dxf/column_dxf.dart' show DxfLayers;
import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/shop_sheet.dart';
import 'package:astruct/dxf/shop_sheets.dart';
import 'package:astruct/footing_engine.dart';

import 'dxf_guard.dart';
import 'fixtures/his_project.dart';
import 'schedule_materials_fixture.dart';

/// The numbers a plan's chain prints along one axis, in the order they print.
List<int> chain(DxfDocument doc, DxfDimAxis axis) => [
  for (final e in doc.entities)
    if (e is DxfDimension && e.axis == axis && e.layer == DxfLayers.dims)
      if (e.textOverride != null) int.parse(e.textOverride!),
];

void main() {
  setUp(projectWithMaterials);

  final model = hisProject().model;
  final totalX = (model.xSpans.fold<double>(0, (a, b) => a + b) * 1000).round();
  final totalY = (model.ySpans.fold<double>(0, (a, b) => a + b) * 1000).round();

  test('the foundation plan chain adds up to the building', () {
    final doc = foundationPlanSheet(
      model: model,
      footings: footingsForModel(model, config: sampleFootingsConfig),
      projectName: 'Chain',
      levelNote: '-1.500 m',
      coverNote: '50 mm',
    );
    final x = chain(doc, DxfDimAxis.x);
    final y = chain(doc, DxfDimAxis.y);
    expect(x, isNotEmpty, reason: 'the plan carries no chain along X');
    expect(y, isNotEmpty, reason: 'the plan carries no chain along Y');
    expect(x.fold<int>(0, (a, b) => a + b), totalX);
    expect(y.fold<int>(0, (a, b) => a + b), totalY);
  });

  test('the column plan chain adds up to the building', () {
    final doc = columnPlanSheet(
      model: model,
      columns: convergeColumns(
        model,
        config: const ColumnsConfig(fcu: 30, fy: 400),
      ).design,
      projectName: 'Chain',
      levelNote: 'FFL +0.000 m',
      coverNote: '25 mm',
    );
    expect(chain(doc, DxfDimAxis.x).fold<int>(0, (a, b) => a + b), totalX);
    expect(chain(doc, DxfDimAxis.y).fold<int>(0, (a, b) => a + b), totalY);
  });

  test('the beam frame plan chain adds up to the building', () {
    final doc = beamFramePlanSheet(
      model: model,
      projectName: 'Chain',
      levelNote: '-1.500 m',
      coverNote: '35 mm',
    );
    expect(chain(doc, DxfDimAxis.x).fold<int>(0, (a, b) => a + b), totalX);
    expect(chain(doc, DxfDimAxis.y).fold<int>(0, (a, b) => a + b), totalY);
  });

  test('every sheet of a set prints the set paper, and only it', () {
    Set<({String number, String title, DxfDocument sheet})> build(
      SheetPaper? paper,
    ) => builtShopSheets(
      model: model,
      columns: convergeColumns(
        model,
        config: const ColumnsConfig(fcu: 30, fy: 400),
      ).design,
      footings: footingsForModel(model, config: sampleFootingsConfig),
      projectName: 'Paper',
      levelNote: '-1.500 m',
      coverNote: '50 mm',
      concreteNote: 'fcu 30 N/mm2',
      covers: const CoverInputs(durabilityCoverMm: 35),
      paper: paper,
      date: DateTime(2026, 12, 27),
    ).toSet();

    void check(SheetPaper? paper, String label, String other) {
      for (final s in build(paper)) {
        final texts = readDxf(s.sheet.toDxf()).texts
            .map((t) => t.text.trim())
            .toList();
        expect(
          texts,
          contains(label),
          reason: '${s.number} does not print $label on the $label set',
        );
        expect(
          texts,
          isNot(contains(other)),
          reason: '${s.number} prints $other inside a $label set',
        );
      }
    }

    check(null, 'A2', 'A3');
    check(SheetPaper.a3, 'A3', 'A2');
  });
}
