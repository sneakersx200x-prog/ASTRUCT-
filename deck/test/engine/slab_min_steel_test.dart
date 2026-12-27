// The minimum steel of a slab, cl. 6-2-1-2-3 item 1, printed 6-6 to 6-7.
//
// The clause prints one ratio (0.6 A_c / f_y) and two floors under it, chosen
// by steel class: 0.25% of A_c for ordinary mild steel, or 0.15% at f_cu <= 30
// rising on a straight line to 0.18% at f_cu >= 40 for high-strength deformed
// bars. The app has no steel-class input, so every slab engine applies the
// deformed-bar floor, and these tests hold that one function to the clause and
// the engines to the function.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/k_limits.dart';

void main() {
  test('the deformed-bar floor is 0.15% at fcu 30 and 0.18% at fcu 40', () {
    // fy low enough that the 0.6/fy ratio is below the floor.
    expect(
      minimumSlabSteelPerMeterMm2(
        thicknessMm: 200,
        fy: 500,
        fcu: 30,
        steelClass: SlabSteelClass.highStrength,
      ),
      closeTo(0.0015 * 1000 * 200, 1e-9),
    );
    expect(
      minimumSlabSteelPerMeterMm2(
        thicknessMm: 200,
        fy: 500,
        fcu: 40,
        steelClass: SlabSteelClass.highStrength,
      ),
      closeTo(0.0018 * 1000 * 200, 1e-9),
    );
    // 35 is halfway between 30 and 40, and the clause takes the line between.
    expect(
      minimumSlabSteelPerMeterMm2(
        thicknessMm: 200,
        fy: 500,
        fcu: 35,
        steelClass: SlabSteelClass.highStrength,
      ),
      closeTo(0.00165 * 1000 * 200, 1e-9),
    );
  });

  test('the mild-steel floor is 0.25% and it is not the deformed one', () {
    final mild = minimumSlabSteelPerMeterMm2(
      thicknessMm: 200,
      fy: 350,
      fcu: 30,
      steelClass: SlabSteelClass.mild,
    )!;
    final deformed = minimumSlabSteelPerMeterMm2(
      thicknessMm: 200,
      fy: 350,
      fcu: 30,
      steelClass: SlabSteelClass.highStrength,
    )!;
    expect(mild, closeTo(0.0025 * 1000 * 200, 1e-9));
    // At fy 350 the ratio 0.6/fy is 0.171%, which beats the deformed floor of
    // 0.15% but sits below the mild floor of 0.25%: so the two classes give
    // different numbers, and the app applies the smaller one to every slab.
    expect(deformed, closeTo(0.6 * 1000 * 200 / 350, 1e-9));
    expect(mild / deformed, closeTo(0.0025 / (0.6 / 350), 1e-9));
  });

  test('the ratio governs when it is above both floors', () {
    expect(
      minimumSlabSteelPerMeterMm2(
        thicknessMm: 200,
        fy: 240,
        fcu: 30,
        steelClass: SlabSteelClass.mild,
      ),
      closeTo(0.6 * 1000 * 200 / 240, 1e-9),
    );
  });

  test('no steel class means no number', () {
    expect(
      minimumSlabSteelPerMeterMm2(
        thicknessMm: 200,
        fy: 420,
        fcu: 30,
      ),
      isNull,
    );
  });

  test('the floor is on the gross section, not on d', () {
    // Two thicknesses with the same bar and cover differ by the ratio of the
    // gross sections, not of the effective depths.
    final a = minimumSlabSteelPerMeterMm2(
      thicknessMm: 200,
      fy: 500,
      fcu: 30,
      steelClass: SlabSteelClass.highStrength,
    )!;
    final b = minimumSlabSteelPerMeterMm2(
      thicknessMm: 300,
      fy: 500,
      fcu: 30,
      steelClass: SlabSteelClass.highStrength,
    )!;
    expect(b / a, closeTo(300 / 200, 1e-9));
  });

  test('the sweep: the function agrees with the four-term max it replaced', () {
    // The old form, term for term, with the duplicated 0.6 A_c / f_y kept: the
    // point of the sweep is that the duplicate was dead and that removing it
    // changes nothing.
    double oldForm(double t, double fy, double fcu) {
      final rhoS = () {
        final base = 0.6 / fy;
        if (fy <= 280) return base;
        final v = 0.0015 + 0.00003 * ((fcu - 30).clamp(0.0, 10.0));
        return base > v ? base : v;
      }();
      final terms = [
        0.6 * 1000 * t / fy,
        0.0015 * 1000 * t,
        0.6 * 1000 * t / fy,
        rhoS * 1000 * t,
      ];
      return terms.reduce((a, b) => a > b ? a : b);
    }

    var cases = 0;
    for (final fy in [240.0, 350.0, 400.0, 420.0, 500.0]) {
      for (final fcu in [25.0, 30.0, 35.0, 40.0, 45.0]) {
        for (final t in [100.0, 140.0, 180.0, 200.0, 250.0, 300.0]) {
          final got = minimumSlabSteelPerMeterMm2(
            thicknessMm: t,
            fy: fy,
            fcu: fcu,
            steelClass: SlabSteelClass.highStrength,
          )!;
          expect(got, closeTo(oldForm(t, fy, fcu), 1e-9),
              reason: 'fy $fy fcu $fcu t $t');
          cases++;
        }
      }
    }
    expect(cases, 150);
  });
}
