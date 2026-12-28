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

void main() {
  test('a designed column gives a footing on its own base load', () {
    // A config the design runs on: two grades and the column's two end cases.
    const config = ColumnsConfig(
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
          // The moments below are zeroed on purpose, not entered: the case is
          // "the same column without its moments", and the flag says so.
          momentsEntered: false,
          type: f.type,
          puKN: f.puKN,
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
    final out = footingsFromColumns(workbookReferenceDesign());
    expect(out.inputs, isEmpty);
    expect(out.notComputed, isNotNull);
    expect(out.notComputed, contains('did not run'));
    expect(out.missing, contains('f_cu'));
    // One of the two missing, and it names that one.
    final noEnd = footingsFromColumns(
      workbookReferenceDesign(const ColumnsConfig(fcu: 30, fy: 400)),
    );
    expect(noEnd.missing, contains('end cases'));
    expect(noEnd.missing, isNot(contains('f_cu')));
  });

  test('a row whose moments were never entered is not a design', () {
    // Zero is a moment. A row that says its moments were not entered carries
    // the sentence, and it does not govern the family's utilisation.
    const config = ColumnsConfig(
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
}
