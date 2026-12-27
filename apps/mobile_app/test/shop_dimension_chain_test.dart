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

  test('every dimension on a plan prints a filled arrow at both ends', () {
    // The chain's numbers are read between the arrows: a dimension line with a
    // bare end is a length with no start, and a SOLID whose corners are written
    // in the wrong order fills nothing at all - it prints as a hairline nobody
    // can see at 1:50. So: two solids per dimension, and each one is a triangle
    // with an area, read back the way a DXF reader un-crosses a solid.
    // The plans of the set: the foundation, the columns, the beam frame.
    final sheets = <DxfDocument>[
      foundationPlanSheet(
        model: model,
        footings: footingsForModel(model, config: sampleFootingsConfig),
        projectName: 'Arrows',
        levelNote: '-1.500 m',
        coverNote: '50 mm',
      ),
      columnPlanSheet(
        model: model,
        columns: convergeColumns(
          model,
          config: const ColumnsConfig(fcu: 30, fy: 400),
        ).design,
        projectName: 'Arrows',
        levelNote: 'FFL +0.000 m',
        coverNote: '25 mm',
      ),
      beamFramePlanSheet(
        model: model,
        projectName: 'Arrows',
        levelNote: '-1.500 m',
        coverNote: '35 mm',
      ),
    ];
    var checked = 0;
    for (final doc in sheets) {
      final dxf = doc.toDxf();
      final groups = dxf.split('\n  0\n');
      var dims = 0;
      var solids = 0;
      for (final g in groups) {
        final kind = g.trim().split('\n').first.trim();
        if (kind == 'DIMENSION') dims++;
        if (kind != 'SOLID') continue;
        solids++;
        double at(String code) {
          final m = RegExp('\n ?$code\n([-0-9.]+)').firstMatch(g);
          return m == null ? 0 : double.parse(m.group(1)!);
        }

        // A reader takes the corners 1, 2, 4, 3: 10, 11, 13 are the triangle.
        final ax = at('10'), ay = at('20');
        final bx = at('11'), by = at('21');
        final cx = at('13'), cy = at('23');
        final area =
            ((bx - ax) * (cy - ay) - (cx - ax) * (by - ay)).abs() / 2;
        expect(
          area,
          greaterThan(0.5),
          reason: 'a dimension arrow has no area ($area mm2)',
        );
      }
      if (dims == 0) continue;
      expect(
        solids,
        2 * dims,
        reason: '$dims dimensions but $solids arrowheads',
      );
      checked += dims;
    }
    expect(checked, greaterThan(0), reason: 'no plan printed a dimension');
  });
}
