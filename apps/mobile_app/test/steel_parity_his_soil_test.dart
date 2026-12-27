// The footing bill on HIS soil, against his own bill's figures.
//
// The other fixture enters 150 kPa, which is a different building from his: a
// pad sized on 150 is 1.77 times the area of one sized on 250, and its steel
// follows. So a comparison against his 52.79 m3 and 1,544.96 kg on that fixture
// compares two soils, not two calculations.
//
// This one enters his own 250 kPa and his founding depth, and asserts his two
// figures. If they do not come out, the failure message carries the number that
// did come out and how far it is in per cent - because a difference of 2 % and a
// difference of 77 % are two different findings, and only one of them is about
// the engine.
//
// His figures, from the file whose BOQ!E32 is 22,427.9234772994:
//   footing concrete  BOQ D12  ft_vol_t          52.79 m3
//   footing steel     D28+D29 = Footings!M6      1,544.96 kg
//   twelve pads, 2.05 x 2.05 to 3.05 x 3.05, 714 thick, 11 to 18 bars a way
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/footing_engine.dart';

import 'steel_bill_fixture.dart';

/// The same project, on the soil his sheet is sized on.
void villaOnHisSoil() => villaWithInputs(
  name: 'Villa 04 - his soil',
  qAllow: 250,
);

void main() {
  test('his soil, his footing bill', () {
    villaOnHisSoil();
    final design = footingsForModel(
      BuildingModel(),
      config: footingsConfigFromAppState(),
    );
    final conc = design.results.fold<double>(0, (a, r) => a + r.concreteM3);
    final kg = design.results.fold<double>(0, (a, r) => a + r.kgTotal);

    // ignore: avoid_print
    void line(String s) => print(s);
    line('pads: ${design.results.length}');
    for (final f in design.results) {
      line(
        '${f.code.padRight(6)} ${f.sizeBM.toStringAsFixed(2)}x'
        '${f.sizeLM.toStringAsFixed(2)} t=${f.thicknessMm.toStringAsFixed(0)} '
        'bars=${f.barsB}x${f.barsL} '
        'kg=${f.kgTotal.toStringAsFixed(1)} '
        'conc=${f.concreteM3.toStringAsFixed(2)}',
      );
    }
    line('concrete ${conc.toStringAsFixed(2)} m3 against his 52.79');
    line('steel ${kg.toStringAsFixed(1)} kg against his 1,544.96');

    String pct(double got, double his) =>
        '${((got / his - 1) * 100).toStringAsFixed(1)} %';

    // His soil, his pads: a difference here is the engine's, and the reason
    // string says how big it is and in which direction.
    expect(
      conc,
      closeTo(52.79, 1.0),
      reason:
          'concrete ${conc.toStringAsFixed(2)} m3 against his 52.79 m3, '
          '${pct(conc, 52.79)}',
    );
    expect(
      kg,
      closeTo(1544.96, 40),
      reason:
          'steel ${kg.toStringAsFixed(1)} kg against his 1,544.96 kg, '
          '${pct(kg, 1544.96)}',
    );
  });
}
