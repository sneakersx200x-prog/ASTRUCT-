// The minimum steel of a slab, cl. 6-2-1-2-3 item 1, printed 6-6 to 6-7.
//
// The clause prints one ratio (0.6 A_c / f_y) and two floors under it, chosen
// by steel class: 0.25% of A_c for ordinary mild steel, or 0.15% at f_cu <= 30
// rising on a straight line to 0.18% at f_cu >= 40 for high-strength deformed
// bars. The class comes from the grade today (there is no class field on the
// screen yet), and a grade the clause does not sort falls back to the mild
// floor, the larger one, with slabSteelClassAssumed saying so. These tests hold
// the one function to the clause: the five numbers on the page are written out
// here by hand, not taken from the function.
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

  test('no steel class falls back to the mild floor, the larger one', () {
    final assumed = minimumSlabSteelPerMeterMm2(
      thicknessMm: 200,
      fy: 420,
      fcu: 30,
    )!;
    final mild = minimumSlabSteelPerMeterMm2(
      thicknessMm: 200,
      fy: 420,
      fcu: 30,
      steelClass: SlabSteelClass.mild,
    )!;
    final deformed = minimumSlabSteelPerMeterMm2(
      thicknessMm: 200,
      fy: 420,
      fcu: 30,
      steelClass: SlabSteelClass.highStrength,
    )!;
    expect(assumed, closeTo(mild, 1e-9));
    expect(assumed, greaterThan(deformed));
    expect(slabSteelClassAssumed(420), isFalse);
    expect(slabSteelClassAssumed(320), isTrue);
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

  group('the class comes from the grade', () {
    test('240 and 280 are mild, 360 and above are deformed', () {
      expect(slabSteelClassForFy(240), SlabSteelClass.mild);
      expect(slabSteelClassForFy(280), SlabSteelClass.mild);
      expect(slabSteelClassForFy(360), SlabSteelClass.highStrength);
      expect(slabSteelClassForFy(420), SlabSteelClass.highStrength);
      expect(slabSteelClassForFy(500), SlabSteelClass.highStrength);
    });

    test('a grade between 280 and 360 has no class', () {
      expect(slabSteelClassForFy(300), isNull);
      expect(slabSteelClassForFy(320), isNull);
      expect(slabSteelClassForFy(359), isNull);
    });

    test('fy 280 at 200 mm is 500 mm2/m, not 428.6', () {
      final a = minimumSlabSteelPerMeterMm2(
        thicknessMm: 200,
        fy: 280,
        fcu: 30,
        steelClass: slabSteelClassForFy(280),
      )!;
      expect(a, closeTo(500, 1e-9));
      // What the app applied before the class existed: 0.6 A_c / f_y.
      expect(0.6 * 1000 * 200 / 280, closeTo(428.571, 0.001));
    });

    test('fy 240 at 200 mm is 500 either way', () {
      final mild = minimumSlabSteelPerMeterMm2(
        thicknessMm: 200,
        fy: 240,
        fcu: 30,
        steelClass: slabSteelClassForFy(240),
      )!;
      expect(mild, closeTo(500, 1e-9));
      expect(0.6 * 1000 * 200 / 240, closeTo(500, 1e-9));
    });

    test('fy 400 is 300 at fcu 30 and 360 at fcu 40', () {
      for (final (fcu, expected) in [(30.0, 300.0), (40.0, 360.0)]) {
        final v = minimumSlabSteelPerMeterMm2(
          thicknessMm: 200,
          fy: 400,
          fcu: fcu,
          steelClass: slabSteelClassForFy(400),
        )!;
        expect(v, closeTo(expected, 1e-9), reason: 'fcu $fcu');
      }
    });

    test('fy 320 has no class: the mild floor stands in and says so', () {
      final v = minimumSlabSteelPerMeterMm2(
        thicknessMm: 200,
        fy: 320,
        fcu: 30,
        steelClass: slabSteelClassForFy(320),
      )!;
      expect(v, closeTo(500, 1e-9));
      expect(slabSteelClassAssumed(320), isTrue);
    });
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

  // The mild floor and the 0.6/f_y ratio meet at fy = 240 and part above it.
  // The engine used to return the ratio alone for every grade at or below 280,
  // so a 280 slab took 0.214 % of Ac where the clause asks 0.25 % - right at
  // one grade by coincidence, short at every other.
  test('a mild grade takes 0.25 % of Ac, not 0.6/f_y', () {
    expect(
      minimumSlabSteelPerMeterMm2(
        thicknessMm: 200,
        fy: 240,
        fcu: 30,
        steelClass: slabSteelClassForFy(240),
      ),
      closeTo(0.0025 * 1000 * 200, 1e-9),
    );
    expect(
      minimumSlabSteelPerMeterMm2(
        thicknessMm: 200,
        fy: 280,
        fcu: 30,
        steelClass: slabSteelClassForFy(280),
      ),
      closeTo(0.0025 * 1000 * 200, 1e-9),
      reason: '0.6/280 is 0.214 %, under the mild floor of 0.25 %',
    );
    // And the grade sorts as mild, so the floor is the answer and not a
    // stand-in: a grade with no class would take the same floor by accident.
    expect(slabSteelClassForFy(240), SlabSteelClass.mild);
    expect(slabSteelClassForFy(280), SlabSteelClass.mild);
    expect(slabSteelClassAssumed(280), isFalse);
  });
}
