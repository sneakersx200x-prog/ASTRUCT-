// The footings come from the columns the app designed, not from a typed list.
//
// The screen used to open on `sampleFootings()`: rows written into the engine
// file with a 1041.055854985 kN column on the first of them, which is nobody's
// building. These two cases pin the two things that replace it: the load and
// the moment come from the column's own bottom group, and a column the frame
// never reached gets no row at all.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/footing_from_columns.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';
import '../fixtures/cover_fixture.dart';

void main() {
  test('a designed column gives a footing on its own base load', () {
    // A config the design runs on: two grades and the column's two end cases.
    const config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
      fcu: 30,
      fy: 400,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.two,
    );
    final design = workbookReferenceDesign(config);
    final out = footingsFromColumns(design);

    expect(design.groups, isNotEmpty);
    expect(out.inputs.length, design.byLocation.length);
    // One row per column, not one per group: a column with two groups is one
    // footing, under the bottom one.
    expect(out.inputs.length, lessThan(design.groups.length));
    expect(out.refused, isEmpty);

    for (final f in out.inputs) {
      final base = design.byLocation
          .firstWhere((l) => l.first.code.split('-').first == f.code)
          .first;
      // The base load, the section at the ground, and the type the plan gives.
      expect(f.puKN, base.puKN);
      expect(f.columnBMm, base.bMm);
      expect(f.columnHMm, base.hMm);
      expect(f.type.code, base.type.code);
      // The moment at the ground where the design breaks it down by storey,
      // and the row's own where it does not. Never zero unless the frame's own
      // moment is zero.
      expect(
        f.mxKNm,
        base.mxByStoreyKNm.isNotEmpty ? base.mxByStoreyKNm.first : base.mxKNm,
      );
      expect(
        f.myKNm,
        base.myByStoreyKNm.isNotEmpty ? base.myByStoreyKNm.first : base.myKNm,
      );
      expect(f.momentsEntered, isTrue);
    }

    // The rows reach the footing engine, and the moments are in the design: a
    // column carrying a joint moment comes out larger than the same column
    // with its moments zeroed.
    final withMoments = FootingsDesign(sampleFootingsConfig, out.inputs);
    final without = FootingsDesign(sampleFootingsConfig, [
      for (final f in out.inputs)
        FootingInput(
          code: f.code,
          type: f.type,
          puKN: f.puKN,
          deadKN: null,
          columnBMm: f.columnBMm,
          columnHMm: f.columnHMm,
          mxKNm: 0,
          myKNm: 0,
        ),
    ]);
    expect(withMoments.results, isNotEmpty);
    expect(withMoments.results.length, without.results.length);
    final a = withMoments.results.first;
    final b = without.results.first;
    expect(a.sizeBM >= b.sizeBM, isTrue);
    expect(a.sizeBM > b.sizeBM || a.sizeLM > b.sizeLM, isTrue);
  });

  test('a design that did not run is a sentence, not an empty list', () {
    // No grades and no end cases: the design produces no group, and an empty
    // list on its own is the "nothing here, nobody knows why" this round is
    // about. The caller is told which input stopped it.
    // No grades and no end cases: the config carries the cover the engine now
    // requires and nothing else, so f_cu and the ends are what is missing.
    final out = footingsFromColumns(workbookReferenceDesign(
      const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm),
    ));
    expect(out.inputs, isEmpty);
    expect(out.notComputed, isNotNull);
    expect(out.notComputed, contains('did not run'));
    expect(out.missing, contains('f_cu'));
    // One of the two missing, and it names that one.
    final noEnd = footingsFromColumns(
      workbookReferenceDesign(const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, fcu: 30, fy: 400)),
    );
    expect(noEnd.missing, contains('end cases'));
    expect(noEnd.missing, isNot(contains('f_cu')));
  });

  test('a row whose moments were never entered is not a design', () {
    // Zero is a moment. A row that says its moments were not entered carries
    // the sentence, and it does not govern the family's utilisation.
    const config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
      fcu: 30,
      fy: 400,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.two,
    );
    final out = footingsFromColumns(workbookReferenceDesign(config));
    final zeroed = FootingsDesign(sampleFootingsConfig, [
      for (final f in out.inputs)
        FootingInput(
          code: f.code,
          type: f.type,
          puKN: f.puKN,
          deadKN: null,
          columnBMm: f.columnBMm,
          columnHMm: f.columnHMm,
          mxKNm: 0,
          myKNm: 0,
          momentsEntered: false,
        ),
    ]);
    expect(zeroed.notComputed.length, zeroed.results.length);
    expect(zeroed.notComputed.first.$2, startsWith('not computed'));
    expect(zeroed.worstUtilisation, 0);
    // The same rows with their moments entered do have a design.
    final entered = FootingsDesign(sampleFootingsConfig, out.inputs);
    expect(entered.notComputed, isEmpty);
    expect(entered.worstUtilisation, greaterThan(0));
  });

  test('a column the frame never reached gets no footing, and is named', () {
    const ColumnsConfig config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
      fcu: 30,
      fy: 400,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.two,
    );
    final full = footingsFromColumns(workbookReferenceDesign(config));
    // The design ran, and one column of it has no frame: every other column
    // still gets its row, and that one is named with the reason.
    final design = ColumnsDesign(
      config,
      workbookReferenceDesign(config).locations,
      unanalysed: const ['C8'],
    );
    final out = footingsFromColumns(design);
    expect(out.inputs.length, full.inputs.length - 1);
    expect(out.inputs.map((FootingInput f) => f.code), isNot(contains('C8')));
    expect(out.refused.length, 1);
    expect(out.refused.first.$1, 'C8');
    expect(out.refused.first.$2, 'no frame analysis');
  });

  test('the model path and the columns path take the same moment', () {
    // The footing stands under the bottom group and takes that group's own
    // moment. The model path took the column's envelope over every storey
    // instead - a moment the ground never sees - and every pad on a
    // multi-storey building came out one size larger: C1 was 2.25 m on the
    // envelope (61.3 / 95.3 kN m) where its base moment is 28.7 / 45.1 and its
    // pad is 2.00 m. One rule, and both paths now take the same number.
    const ColumnsConfig config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
      fcu: 30,
      fy: 400,
      nFloors: 5,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    );
    final Project project = Project(name: 'one building');
    project.setValue('slab', 'fcu', 30);
    project.setValue('slab', 'fy', 400);
    final BuildingModel model = BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 5,
      inputs: ProjectInputs(
        project: project,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    const FootingsConfig footing = FootingsConfig(
qAllow: 250,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 400,
      serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );
    final fromColumns = FootingsDesign(
      footing,
      footingsFromColumns(modelColumnDesign(model, const [], config)).inputs,
    );
    final fromModel = footingsForModel(
      model,
      lateralCases: const [],
      config: footing,
      columnsConfig: columnsConfigOf(
      model: model,
      project: model.inputs?.project,
      fcu: footing.fcu,
      fy: footing.fy,
      lateralCases: const <LateralCase>[],
      seismicProject: false,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
    );
    expect(fromModel.inputs.length, fromColumns.inputs.length);
    for (var i = 0; i < fromColumns.inputs.length; i++) {
      // C1 here and C1-G1 there: the same column, named by its group on the
      // model path because the model's footings carry the group they stand on.
      expect(
        fromModel.inputs[i].code.split('-').first,
        fromColumns.inputs[i].code.split('-').first,
      );
      expect(fromModel.inputs[i].mxKNm, fromColumns.inputs[i].mxKNm);
      expect(fromModel.inputs[i].myKNm, fromColumns.inputs[i].myKNm);
      expect(fromModel.results[i].sizeBM, fromColumns.results[i].sizeBM);
      expect(fromModel.results[i].sizeLM, fromColumns.results[i].sizeLM);
    }
  });
}
