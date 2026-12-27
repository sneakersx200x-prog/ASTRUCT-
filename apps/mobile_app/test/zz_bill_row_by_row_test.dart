// The bill, printed row by row, so it can be compared with his workbook's own
// BOQ cell by cell.
//
// Nothing here asserts a number: the numbers are the question. It prints the
// app's rows for the building the app opens on, and the sheet figures they are
// compared against, so a reader can see where a difference comes from instead
// of arguing about a total.
//
// His workbook (sha256 7f22a1d0... build280, the file whose BOQ!E32 is
// 22,427.9234772994) says, net of its own 8 % waste:
//   slabs      8,649.14 kg   BOQ D20, SUMPRODUCT(sl_mass, sl_apan)*n_floors
//   beams      6,009.09 kg   BOQ D22:D25, 1,201.82 a storey x 5
//   columns    3,940.90 kg   D26+D27 = Columns!G6
//   footings   1,544.96 kg   D28+D29 = Footings!M6, 12 pads
//   tie beams    622.50 kg   D30
//   total     20,766.59 kg   D32, gross 22,427.92 with st_waste 8 %
// Its footing concrete is 52.79 m3 (BOQ D12) and its soil is 250 kPa (net
// 218.80), while the app's own project fixture enters 150 kPa - so a footing
// comparison against his bill is a comparison of two soils unless that changes.
//
// This is the release line's version: the element list comes from
// elementsFromProject(), which is what the schedule page prints.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/bar_schedules_screen.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/footing_engine.dart';

import 'results_project_fixture.dart';

void main() {
  test('print the bill, row by row', () {
    villaWithInputs();
    // ignore: avoid_print
    void line(String s) => print(s);

    final elements = elementsFromProject();
    final model = BuildingModel();

    line('=== the elements ===');
    for (final e in elements) {
      line(
        '${e.code.padRight(10)} ${e.kind.padRight(16)} '
        'elements ${e.elements}  rows ${e.rows.length}  '
        'kg ${e.totalKg.toStringAsFixed(1)}',
      );
      for (final r in e.rows) {
        line(
          '    ${r.mark.padRight(12)} ${r.role.padRight(34)} '
          '${r.diameterMm.toStringAsFixed(0).padLeft(3)}mm '
          '@${r.spacingMm.toStringAsFixed(0).padLeft(4)} '
          'n=${r.count.toString().padLeft(4)} '
          'cut=${r.cutMm.toStringAsFixed(0).padLeft(6)}mm '
          'kg=${r.counted ? r.weightKg.toStringAsFixed(1) : '-'}'
          '${r.counted ? '' : '  (${r.cannotCount})'}',
        );
      }
    }

    line('=== the totals by kind ===');
    var total = 0.0;
    for (final k in <String>[
      'Slab',
      'Beam',
      'Column',
      'Footing',
      'Pile cap',
      'Combined footing',
    ]) {
      final kg = elements
          .where((e) => e.kind == k)
          .fold<double>(0, (a, e) => a + e.totalKg);
      total += kg;
      line('  $k: ${kg.toStringAsFixed(1)} kg');
    }
    line('  ALL: ${total.toStringAsFixed(1)} kg');
    line('  the page prints: ${setTotalKgForTest().toStringAsFixed(1)} kg');

    line('=== the footings, and their concrete ===');
    final design = footingsForModel(
      model,
      config: footingsConfigFromAppState(),
    );
    for (final f in design.results) {
      line(
        '${f.code.padRight(6)} ${f.sizeBM.toStringAsFixed(2)}x'
        '${f.sizeLM.toStringAsFixed(2)} t=${f.thicknessMm.toStringAsFixed(0)} '
        'bars=${f.barsB}x${f.barsL} spacing '
        '${f.spacingB.toStringAsFixed(0)}/${f.spacingL.toStringAsFixed(0)} '
        'kg=${f.kgTotal.toStringAsFixed(1)} '
        'conc=${f.concreteM3.toStringAsFixed(2)} m3',
      );
    }
    final conc = design.results.fold<double>(0, (a, r) => a + r.concreteM3);
    final kg = design.results.fold<double>(0, (a, r) => a + r.kgTotal);
    line(
      'footings: ${design.results.length} pads, '
      'concrete ${conc.toStringAsFixed(2)} m3 (his bill 52.79), '
      'steel ${kg.toStringAsFixed(1)} kg (his bill 1,544.96)',
    );
    line('qAllow in this project: ${footingsConfigFromAppState().qAllow}');

    // What can be asserted: the page's total is the elements' total, and the
    // bill's four parts add up to the bill. The sheet's own figures are printed
    // above and NOT asserted: this project enters 150 kPa where his sheet sizes
    // on 250, so its pads are 1.77 times his and its steel follows. An expect on
    // 52.79 m3 would be an assertion that two different soils are one.
    final sum = elements.fold<double>(0, (a, e) => a + e.totalKg);
    expect(sum, closeTo(setTotalKgForTest(), 1e-6));
    line('the elements sum to ${sum.toStringAsFixed(1)} kg, the page to '
        '${setTotalKgForTest().toStringAsFixed(1)} kg');
  });
}
