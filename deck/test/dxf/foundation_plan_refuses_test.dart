import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/foundation_plan_dxf.dart';
import 'package:astruct/dxf/plate_build.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_footings.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';

// Two ways a foundation plan lies while looking finished.
//
// One: the engine refuses - a soil density nobody entered, a column design with
// no ends - and the plan still draws its grid, its axes, its dimensions and its
// levels. A sheet that is complete in every part except the pads is worse than
// an obviously missing one: a missing sheet gets stopped at, and this one gets
// poured.
//
// Two: two pads share a code. The type map is keyed by the pad, so the second
// one keeps the first one's entry, both print the same tag, and the steel of one
// is read off the row of the other.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  BuildingModel model() {
    final Project p = Project(name: 'plan refusal fixture');
    p.setValue('model', 'columnBraceX', 2);
    p.setValue('model', 'columnBraceY', 2);
    // The cover the column is designed with, Table 4-13 read through the
    // project's exposure section. 25 mm is the value the reference building
    // states (`reference_project.dart`: `cover/column` 25), and it is the cover
    // this fixture's own slab module is poured at. Absent, the design refuses
    // with «the concrete cover» - correctly: the cover is an input, not the
    // app's to choose - and the plan came back with no pad for a reason nobody
    // read.
    p.setValue('cover', 'column', 25);
    // And the exposure section the cover table is read through, Table 4-11:
    // section 2, unprotected tension faces, which is the section the reference
    // building states (`reference_project.dart`: `cover/crackSection` second)
    // for a building in the open air. Without it the design refuses again, and
    // this time with «the exposure section».
    p.setValue('cover', 'crackSection', 'second');
    return BuildingModel.forTests(
      xSpans: const [5, 5, 5],
      ySpans: const [6, 6],
      floors: 5,
      inputs: ProjectInputs(project: p),
    );
  }

  List<String> words(DxfDocument doc) => <String>[
        for (final e in doc.entities)
          if (e is DxfText) e.text,
      ];

  test('a refused design is refused by name, and the sheet says why', () {
    // The config the screen refuses to build: no soil density. The engine
    // returns no pad and a row that names the number it is missing.
    const FootingsConfig short = FootingsConfig(
      qAllow: 250,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 400,
      serviceRatio: 1.4,
    );
    final m = model();
    final design = footingsForModel(
      m,
      lateralCases: const [],
      config: short,
      columnsConfig: columnsConfigOf(
      model: m,
      project: m.inputs?.project,
      fcu: short.fcu,
      fy: short.fy,
      lateralCases: const <LateralCase>[],
      seismicProject: false,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
    );
    final placed = footingsOnModel(m, design);
    expect(placed.pads, isEmpty);

    final plate = foundationPlanPlate(
      model: m,
      design: design,
      config: short,
      project: 'refused',
      date: DateTime(2026, 12, 30),
      language: SheetLanguage.english,
    )!;
    // The refusal reaches the caller, not only the paper.
    expect(plate.problems, isNotEmpty,
        reason: 'a plate with no pad is not published: the caller has to be '
            'able to stop on it');
    expect(plate.problems.first, contains('S-02'));
    expect(plate.problems.first, contains('no footing'));
    // And the sheet itself names the reason where a man reads the drawing.
    final onSheet = words(plate.doc).join(' | ');
    expect(onSheet, contains('NO FOOTINGS ARE DRAWN ON THIS PLAN'));
    expect(onSheet.toLowerCase(), contains('density'),
        reason: 'the reason the engine gave is printed, not summarised');
  });

  test('two pads of one code and two depths are two rows and two tags', () {
    final m = model();
    final base = <String, String>{
      for (final c in m.columns) 'C${c.id}': 'C${c.id}',
    };
    expect(base, isNotEmpty);
    // Two pads carrying one code: the engine names a footing by its column, and
    // two of them here are the same name with a different depth.
    FootingNode pad(String id, double x, double depth) => FootingNode(
          id: id,
          xM: x,
          yM: 6,
          widthM: 2.0,
          lengthM: 2.0,
          depthM: depth,
          columnId: id,
          columnBMm: 500,
          columnHMm: 500,
        );
    final plan = FoundationPlanDxf(
      model: m,
      pads: <FootingNode>[pad('C1-G1', 5, 0.45), pad('C1-G1', 10, 0.60)],
    );
    expect(plan.types.length, 2,
        reason: 'the same code at two depths is two types: the depth is what '
            'the bars and the concrete are read at');
    expect(plan.types.map((t) => t.count).toList(), <int>[1, 1]);
  });
}
