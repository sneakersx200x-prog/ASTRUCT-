// The footing family, closed: a footing designed end to end with no sheet
// anywhere.
//
// Nothing in this file reads a workbook, a project file or a screen. Every
// number the design needs is either on the input, on the config, or on a
// clause. The expected values are arithmetic on those:
//
//   service   = Pu / r            = 1000 / 1.4            = 714.2857 kN
//   q_net     = qa - gs*Df - (gc - gs)*t
//             = 250 - 18*1.5 - (25 - 18)*0.40            = 220.2 kN/m2
//   area      = service / q_net   = 714.2857 / 220.2      = 3.2438 m2
//   side      = ceil(sqrt(3.2438), 0.05)                  = 1.85 m
//   p_fact    = Pu / (B*L)        = 1000 / 3.4225         = 292.18 kN/m2
//   p_gross   = service/(B*L) + gc*t + gs*(Df - t)
//             = 208.70 + 10.00 + 19.80                    = 238.50 kN/m2
//
// The last one is the one the soil is checked on, and 238.50 / 250 = 0.954 is
// the utilisation the screen shows.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';

FootingInput _interior() => const FootingInput(
  code: 'ECP',
  type: FootingType.interior,
  puKN: 1000,
  deadKN: null,
  columnBMm: 400,
  columnHMm: 400,
  mxKNm: 0,
  myKNm: 0,
);

void main() {
  test('a footing with no project entered refuses by name, not on zeros', () {
    final d = FootingsDesign(const FootingsConfig(
      soilDensity: 18,
      concreteDensity: 25,
    ), [_interior()]);
    expect(d.results, isEmpty);
    expect(d.missing, hasLength(5));
    expect(
      d.missing.join(' | '),
      contains('allowable bearing pressure'),
    );
    expect(d.missing.join(' | '), contains('founding depth'));
    expect(d.missing.join(' | '), contains('f_cu'));
    expect(d.missing.join(' | '), contains('f_y'));
    expect(d.missing.join(' | '), contains('dead-to-live'));
  });

  test('one interior footing computes from its own inputs alone', () {
    final d = FootingsDesign(
      const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 25,
        fy: 400,
        serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    ),
      [_interior()],
    );
    expect(d.missing, isEmpty);
    final r = d.results.single;

    expect(r.serviceKN, closeTo(1000 / 1.4, 1e-9));
    expect(r.netAllowable, closeTo(250 - 18 * 1.5 - 7 * 0.4, 1e-9));

    expect(r.sizeBM, 1.85);
    expect(r.sizeLM, 1.85);
    expect(r.maxPressure, closeTo(1000 / (1.85 * 1.85), 1e-6));

    final pGross =
        1000 / 1.4 / (1.85 * 1.85) + 25 * 0.4 + 18 * (1.5 - 0.4);
    expect(r.maxGrossPressure, closeTo(pGross, 1e-6));
    expect(r.maxGrossPressure!, lessThanOrEqualTo(250));
    expect(r.utilisation, closeTo(pGross / 250, 1e-6));

    // Nothing in punching, one-way shear or flexure asked for more than the
    // code floor, so the depth is the floor and the steel is the minimum.
    expect(r.thicknessMm, 400);
    expect(r.dActualMm, closeTo(400 - 50 - 16 - 8, 1e-9));
    expect(r.asB, greaterThan(0));
    expect(r.asL, closeTo(r.asB, 1e-9));

    // The quantities follow from the geometry, with no sheet behind them.
    expect(r.concreteM3, closeTo(1.85 * 1.85 * 0.4, 1e-9));
    expect(r.excavationM3, greaterThan(r.concreteM3));
    expect(r.kgTotal, greaterThan(0));
  });

  test('the family totals are the sum of its footings', () {
    final d = FootingsDesign(
      const FootingsConfig(
qAllow: 250,
        foundingDepth: 1.5,
        fcu: 25,
        fy: 400,
        serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    ),
      [
        _interior(),
        const FootingInput(
          code: 'ECP',
          type: FootingType.edge,
          puKN: 1400,
          deadKN: null,
          columnBMm: 400,
          columnHMm: 600,
          mxKNm: 120,
          myKNm: 0,
        ),
      ],
    );
    expect(d.results, hasLength(2));
    expect(
      d.totalConcreteM3,
      closeTo(d.results.fold(0.0, (s, r) => s + r.concreteM3), 1e-9),
    );
    expect(
      d.totalSteelKg,
      closeTo(d.results.fold(0.0, (s, r) => s + r.kgTotal), 1e-9),
    );
    // The edge footing carries the same pressure on a larger footprint, so it
    // is not smaller than the interior one.
    expect(d.results[1].sizeBM, greaterThanOrEqualTo(d.results[0].sizeBM));
  });
}
